import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile
from urllib.parse import quote, urlencode
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


http = build_opener(ProxyHandler({}), NoRedirect())
root = Path.cwd()
url_pattern = re.compile(
    r"https://github\.com/([a-z0-9-]+)/([a-z0-9_.-]+?)"
    r"(?:\.git)?(?:/(tree|commit)/([a-z0-9_./-]+?))?/?(?:[?#].*)?",
    re.I | re.ASCII,
)


def request(req):
    token = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "api").read_text().strip()
    req.add_header("Authorization", "Bearer " + token)
    with http.open(req, timeout=90) as response:
        return json.load(response)


def api(path, data=None, method=None):
    req = Request(os.environ["API"] + path, method=method)
    if data is not None:
        req.add_header("Content-Type", "application/json")
        req.data = json.dumps(data).encode()
    return request(req)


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


def format_note(note, sections):
    text = "\n" + note + "\n"
    title, location, sha = sections[0].split("\n")
    for old in (f"{title} {location} {sha}", f"{title}\n{location} {sha}",
                f"{title} {location}\n{sha}"):
        text = text.replace(f"\n{old}\n", f"\n{sections[0]}\n")
    for a, b in zip(sections, sections[1:]):
        text = text.replace(f"\n{a}\n{b}\n", f"\n{a}\n\n{b}\n")
    missing = [s for s in sections if f"\n{s}\n" not in text]
    result = text[1:-1]
    if missing:
        result += ("\n\n" if result else "") + "\n\n".join(missing)
    return result


def needs_zip(item, name):
    return any(t["name"] == "git-zip" for t in item["tags"]) and not any(
        asset["assetType"] == "userUploaded" and asset.get("fileName") == name
        for asset in item["assets"]
    )


def pages(path, key, **params):
    while True:
        page = api(path + "?" + urlencode(params))
        yield from page[key]
        if not page.get("nextCursor"):
            break
        params["cursor"] = page["nextCursor"]


def git(directory, *args):
    return subprocess.check_output(
        ["git", "-c", "core.hooksPath=/dev/null", "-c", "http.followRedirects=false",
         "-c", "gc.auto=0", *args],
        cwd=directory, text=True, timeout=1200,
    ).strip()


def archive(item):
    url = item["content"].get("url", "")
    match = url_pattern.fullmatch(url)
    if not match:
        raise ValueError("Expected a public GitHub repository, tree or commit URL")
    owner, repo, kind, ref = match.groups()
    if repo in (".", "..") or repo.startswith("-"):
        raise ValueError("Invalid repository name")
    ref = ref or "HEAD"
    exact = re.fullmatch("[a-fA-F0-9]{40}", ref)
    if kind and kind.lower() == "commit" and not exact:
        raise ValueError("Use the full commit SHA")
    if ref.startswith("-") or ".." in ref or "//" in ref:
        raise ValueError("Invalid ref")

    folder = root / owner.lower() / repo.lower()
    mirror = folder / "mirror.git"
    remote = f"https://github.com/{owner}/{repo}.git"
    if folder.parent.is_symlink() or folder.is_symlink() or mirror.is_symlink():
        raise ValueError("Invalid archive path")
    folder.mkdir(parents=True, exist_ok=True)
    fresh = not mirror.exists()
    if fresh:
        with tempfile.TemporaryDirectory(dir=folder) as temp:
            clone = Path(temp) / "mirror.git"
            git(folder, "clone", "--quiet", "--mirror", remote, str(clone))
            clone.rename(mirror)

    pin = "refs/karakeep/" + sha256((item["id"] + url).encode()).hexdigest()
    commit = git(mirror, "for-each-ref", "--format=%(objectname)", pin)
    if not commit:
        if exact or (fresh and ref == "HEAD"):
            try:
                commit = git(mirror, "rev-parse", "--verify", "-q", ref + "^{commit}")
            except subprocess.CalledProcessError:
                pass
        if not commit:
            git(mirror, "fetch", "--quiet", "--no-tags", remote, ref)
            commit = git(mirror, "rev-parse", "--verify", "FETCH_HEAD^{commit}")
        if exact and commit != ref.lower():
            raise ValueError("Unexpected commit")
        git(mirror, "update-ref", pin, commit, "0" * 40)

    if not re.fullmatch("[0-9a-f]{40}", commit) or (exact and commit != ref.lower()):
        raise ValueError("Invalid pin")
    lines = [f"Git archive:\n{mirror} @\n{commit}"]
    lines.append(shlex.join(["git", "clone", f"--revision={commit}", str(mirror), repo]))
    dest = None
    if any(t["name"] == "git-zip" for t in item["tags"]):
        dest = folder / f"{commit[:12]}.zip"
        if dest.is_symlink():
            raise ValueError("Invalid archive path")
        if not dest.exists():
            with tempfile.TemporaryDirectory(dir=folder) as temp:
                out = Path(temp) / "archive.zip"
                git(mirror, "archive", "--format=zip", f"--prefix={repo}/",
                    f"--output={out}", commit)
                out.rename(dest)
        with ZipFile(dest) as saved:
            if saved.comment != commit.encode():
                raise ValueError("ZIP does not match pinned commit")
        lines.append(f"ZIP: {dest}")

    name = f"{repo}-{commit[:12]}.zip"
    previous = item.get("note") or ""
    if not needs_zip(item, name) and format_note(previous, lines) == previous:
        return

    path = "/bookmarks/" + quote(item["id"], safe="")
    current = api(path)
    if current["content"].get("url") != url or not tagged(current):
        return
    note = current.get("note") or ""
    updated = format_note(note, lines)
    if updated != note:
        api(path, {"note": updated}, method="PATCH")
        print(f"Updated note for {repo} @ {commit}")
    if dest is not None and needs_zip(current, name):
        asset_id = upload_zip(dest, name)
        api(path + "/assets", {"id": asset_id, "assetType": "userUploaded"}, method="POST")
        print(f"Attached {name}")


def tagged(item):
    return any(t["name"] == "git-archive" for t in item["tags"])


def main():
    failed = False
    for tag in pages("/tags", "tags", nameContains="git-archive"):
        if tag["name"] != "git-archive":
            continue
        path = "/tags/" + quote(tag["id"], safe="") + "/bookmarks"
        for item in pages(path, "bookmarks", includeContent="false", limit=50):
            try:
                if tagged(item):
                    archive(item)
            except Exception as error:
                print(item["id"], error, file=sys.stderr)
                failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())