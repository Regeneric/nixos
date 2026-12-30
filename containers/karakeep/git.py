import base64
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from hashlib import sha256
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import quote, unquote, urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


http = build_opener(ProxyHandler({}), NoRedirect())
creds = Path(os.environ["CREDENTIALS_DIRECTORY"])
host = os.environ["FORGEJO_HOST"]
user = os.environ["FORGEJO_USER"]
providers = json.loads(os.environ["PROVIDERS"])
routes = {
    "github": {"tree/": "auto", "commit/": "sha", "releases/tag/": "tags"},
    "gitlab": {"tree/": "auto", "commit/": "sha", "tags/": "tags"},
    "bitbucket": {"src/": "auto", "commits/": "sha", "branch/": "heads"},
    "forgejo": {"src/branch/": "heads", "src/tag/": "tags", "src/commit/": "sha",
                "commit/": "sha", "releases/tag/": "tags"},
}
routes["gitea"] = routes["forgejo"]


def source(url):
    if any(ord(c) < 32 for c in url):
        raise ValueError("Invalid URL")
    u = urlsplit(url)
    domain = u.netloc.lower()
    if u.scheme != "https" or not re.fullmatch(r"[a-z0-9.-]+", domain) or domain not in providers:
        raise ValueError("Unsupported Git host")
    kind = providers[domain]
    path = unquote(u.path, errors="strict").removeprefix("/").removesuffix("/")
    if kind == "gitlab":
        project, _, suffix = path.partition("/-/")
    else:
        parts = path.split("/", 2)
        project = "/".join(parts[:2])
        suffix = parts[2] if len(parts) == 3 else ""
    project = project.removesuffix(".git")
    parts = project.split("/")
    if len(parts) < 2 or not all(re.fullmatch(r"[\w][\w.-]*", p, re.ASCII) for p in parts):
        raise ValueError("Invalid repository path")
    remote = f"https://{domain}/{project}.git"
    if not suffix:
        return remote, parts[-1], "HEAD"
    for prefix, mode in routes[kind].items():
        if not suffix.startswith(prefix):
            continue
        ref = suffix[len(prefix):]
        if mode in ("auto", "sha") and re.fullmatch("[0-9a-fA-F]{40}", ref):
            return remote, parts[-1], ref.lower()
        if mode == "sha" or not ref or ref.startswith(("-", "refs/")) or "\0" in ref:
            break
        subprocess.run(["git", "check-ref-format", "refs/heads/" + ref], check=True)
        return remote, parts[-1], ref if mode == "auto" else f"refs/{mode}/{ref}"
    raise ValueError("Expected repository, branch, tag or full commit SHA")


def request(req):
    req.add_header("Authorization", "Bearer " + (creds / "api").read_text().strip())
    with http.open(req, timeout=90) as response:
        return json.load(response)


def api(path, data=None, method=None):
    req = Request(os.environ["API"] + path, method=method)
    if data is not None:
        req.add_header("Content-Type", "application/json")
        req.data = json.dumps(data).encode()
    return request(req)


def pages(path, key, **params):
    while True:
        page = api(path + "?" + urlencode(params))
        yield from page[key]
        if not page.get("nextCursor"):
            break
        params["cursor"] = page["nextCursor"]


def upload_zip(dest, name):
    boundary = os.urandom(24).hex()
    start = (
        f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\n'
        'Content-Type: application/zip\r\n\r\n'
    ).encode()
    end = f"\r\n--{boundary}--\r\n".encode()

    def body():
        yield start
        with dest.open("rb") as stream:
            yield from iter(lambda: stream.read(1024 * 1024), b"")
        yield end

    headers = {
        "Content-Type": f"multipart/form-data; boundary={boundary}",
        "Content-Length": str(len(start) + dest.stat().st_size + len(end)),
    }
    req = Request(os.environ["API"] + "/assets", data=body(), headers=headers)
    return request(req)["assetId"]


def git(cwd, *args, local=False):
    env = os.environ.copy()
    if local:
        secret = (creds / "forgejo").read_text().strip()
        auth = base64.b64encode(f"{user}:{secret}".encode()).decode()
        env.update(GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0=f"http.https://{host}/.extraHeader",
                   GIT_CONFIG_VALUE_0="Authorization: Basic " + auth)
    return subprocess.check_output(
        ["git", "-c", "core.hooksPath=/dev/null", "-c", "http.followRedirects=false",
         "-c", "gc.auto=0", *args], cwd=cwd, env=env, text=True, timeout=1200,
    ).strip()


def refs(url, local=False):
    rows = git(None, "ls-remote", "--refs", url, local=local)
    return {name: sha for sha, name in (line.split("\t") for line in rows.splitlines())}


def target(repo, origin):
    path = f"{user}/{repo}"
    url = f"https://{host}/{path}.git"
    req = Request(f"https://{host}/api/v1/repos/{path}")
    req.add_header("Authorization", "token " + (creds / "forgejo").read_text().strip())
    try:
        with http.open(req, timeout=30) as response:
            meta = json.load(response)
    except HTTPError as error:
        if error.code == 404:
            return url, {}
        raise
    saved = refs(url, local=True) if meta["private"] and meta["full_name"] == path else {}
    if origin not in saved:
        raise ValueError(f"{path} already exists with a different origin")
    return url, saved


def resolve(cwd, ref):
    if re.fullmatch("[0-9a-f]{40}", ref):
        return git(cwd, "rev-parse", "--verify", ref + "^{commit}")
    if ref != "HEAD" and not ref.startswith("refs/"):
        candidates = [f"refs/{kind}/{ref}" for kind in ("heads", "tags")]
        found = git(cwd, "for-each-ref", "--format=%(refname)", *candidates).splitlines()
        matches = [r for r in candidates if r in found]
        if len(matches) != 1:
            raise ValueError("Missing or ambiguous branch/tag")
        ref = matches[0]
    return git(cwd, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}")


def clone(tmp, remote, ref, local=False):
    git(tmp, "clone", "--quiet", "--bare", "--", remote, "mirror.git", local=local)
    cwd = tmp / "mirror.git"
    if re.fullmatch("[0-9a-f]{40}", ref):
        try:
            git(cwd, "cat-file", "-e", ref + "^{commit}")
        except subprocess.CalledProcessError:
            git(cwd, "fetch", "--quiet", "--no-tags", remote, ref, local=local)
    return cwd


def push(cwd, dest, origin, pin, commit, saved):
    rows = git(cwd, "for-each-ref", "--format=%(objectname) %(refname)", "refs/heads", "refs/tags")
    expected = {key: sha for sha, key in (line.split() for line in rows.splitlines())}
    if any(key.startswith("refs/tags/karakeep/") for key in expected):
        raise ValueError("Reserved tag namespace")
    specs = ["refs/heads/*:refs/heads/*", "refs/tags/*:refs/tags/*"]
    for key in (origin, pin):
        if key not in saved:
            specs.append(f"{commit}:{key}")
    expected[pin] = commit
    git(cwd, "push", "--quiet", "--atomic", dest, *specs, local=True)
    actual = refs(dest, local=True)
    if origin not in actual or not expected.items() <= actual.items():
        raise ValueError("Forgejo verification failed")


def tagged(item, label):
    return any(t["name"] == label for t in item["tags"])


def needs_zip(item, name):
    return tagged(item, "git-zip") and not any(
        a["assetType"] == "userUploaded" and a.get("fileName") == name
        for a in item["assets"]
    )


def zip_file(cwd, tmp, repo, commit, name):
    out = tmp / name
    git(cwd, "archive", "--format=zip", f"--prefix={repo}/", f"--output={out}", commit)
    return out


def update_note(text, block):
    start, end = "[karakeep-git]", "[/karakeep-git]"
    section = f"{start}\n{block}\n{end}"
    before, found, tail = text.partition(start)
    if not found:
        return text + ("\n\n" if text else "") + section
    if end not in tail:
        raise ValueError("Incomplete managed note")
    return before + section + tail.partition(end)[2]


def archive(item, tmp):
    path = "/bookmarks/" + quote(item["id"], safe="")
    url = item["content"].get("url", "")
    remote, repo, ref = source(url)
    key = sha256((item["id"] + url).encode()).hexdigest()
    pin = "refs/tags/karakeep/pin-" + key
    origin = "refs/tags/karakeep/origin-" + sha256(remote.encode()).hexdigest()
    folder = Path.cwd() / key
    mirror = folder / "mirror.git"
    if folder.is_symlink() or mirror.is_symlink():
        raise ValueError("Invalid archive path")

    dest, saved = None, {}
    if host and (creds / "forgejo").read_text().strip():
        try:
            dest, saved = target(repo, origin)
        except (URLError, OSError, subprocess.CalledProcessError, ValueError) as error:
            print(f"{repo}: local fallback: {error}", file=sys.stderr)

    sync = tagged(item, "git-sync")
    commit = saved.get(pin)
    if not mirror.exists() and not commit:
        note = item.get("note") or ""
        old = re.search(r"\[karakeep-git\]\nGit archive:\n[^\n]+\n([0-9a-f]{40})\n", note)
        if old and f"\nSource: {url}\n" in note:
            ref = old[1]
        with tempfile.TemporaryDirectory(dir=Path.cwd()) as temp:
            stage = Path(temp)
            cwd = clone(stage, remote, ref)
            sha = resolve(cwd, ref)
            git(cwd, "update-ref", "refs/karakeep/pin", sha)
            stage.rename(folder)

    if mirror.exists():
        if git(mirror, "remote", "get-url", "origin") != remote:
            raise ValueError("Unexpected local origin")
        local = git(mirror, "rev-parse", "--verify", "refs/karakeep/pin^{commit}")
        if commit and commit != local:
            raise ValueError("Conflicting pinned commits")
        commit = local
        if sync:
            try:
                git(mirror, "fetch", "--atomic", "--no-tags", remote,
                    "refs/heads/*:refs/heads/*", "refs/tags/*:refs/tags/*")
            except subprocess.CalledProcessError:
                print(f"{repo}: upstream sync failed", file=sys.stderr)
        if dest:
            try:
                push(mirror, dest, origin, pin, commit, saved)
            except (subprocess.CalledProcessError, OSError, ValueError) as error:
                print(f"{repo}: retained local copy: {error}", file=sys.stderr)
                dest = None
    elif sync:
        latest = refs(remote)
        if any(saved.get(k) != v for k, v in latest.items() if k.startswith(("refs/heads/", "refs/tags/"))):
            with tempfile.TemporaryDirectory() as work:
                cwd = clone(Path(work), remote, "HEAD")
                push(cwd, dest, origin, pin, commit, saved)

    name = f"{repo}-{commit[:12]}.zip"
    current = api(path)
    if current["content"].get("url") != url or not tagged(current, "git-archive"):
        return
    if dest:
        location = dest.removesuffix(".git") + "/commit/" + commit
        src = f"git@{host}:{user}/{repo}.git"
    else:
        location = src = str(mirror)
    lines = [f"Git archive:\n{location}\n{commit}",
             shlex.join(["git", "clone", src]),
             shlex.join(["git", "clone", "--revision=" + commit, src, repo]),
             f"Source: {url}"]
    if tagged(current, "git-zip"):
        if not dest:
            lines.append(f"ZIP: {folder / name}")
        if needs_zip(current, name) or (not dest and not (folder / name).exists()):
            cwd = mirror if mirror.exists() else clone(tmp, dest, commit, local=True)
            out = zip_file(cwd, tmp, repo, commit, name)
            if not dest:
                with tempfile.NamedTemporaryFile(dir=folder, delete=False) as copy:
                    with out.open("rb") as stream:
                        shutil.copyfileobj(stream, copy)
                os.replace(copy.name, folder / name)
            if needs_zip(current, name):
                asset = upload_zip(out, name)
                api(path + "/assets", {"id": asset, "assetType": "userUploaded"}, method="POST")

    note = current.get("note") or ""
    if tagged(current, "git-watch"):
        head = git(None, "ls-remote", remote, "HEAD").split()[0]
        if f"Upstream HEAD: {head}" not in note:
            print(f"{repo}: upstream HEAD {head}")
        lines.append(f"Upstream HEAD: {head}")
    updated = update_note(note, "\n\n".join(lines))
    if updated != note:
        api(path, {"note": updated}, method="PATCH")
    if dest and mirror.exists():
        if not set(folder.iterdir()) <= {mirror, folder / name}:
            raise ValueError("Unexpected files, keeping local archive")
        shutil.rmtree(mirror)
        (folder / name).unlink(missing_ok=True)
        folder.rmdir()


def main():
    failed = False
    for tag in pages("/tags", "tags", nameContains="git-archive"):
        if tag["name"] != "git-archive":
            continue
        path = "/tags/" + quote(tag["id"], safe="") + "/bookmarks"
        for item in pages(path, "bookmarks", includeContent="false", limit=50):
            try:
                if tagged(item, "git-archive"):
                    with tempfile.TemporaryDirectory() as tmp:
                        archive(item, Path(tmp))
            except Exception as error:
                print(item["id"], error, file=sys.stderr)
                failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
