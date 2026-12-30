import hashlib
import http.client
import json
import sys
import time
from pathlib import Path
from urllib.parse import urlsplit

manifest = json.loads(Path(sys.argv[1]).read_text())
groups = manifest["watches"]
base = urlsplit(manifest["baseURL"])
state = Path("nix-watches.json")


def request(path, method="GET", body=None):
    conn = http.client.HTTPConnection("127.0.0.1", 5000, timeout=30)
    headers = {
        "Host": base.netloc,
        "X-Forwarded-Proto": base.scheme,
        "x-api-key": settings["api_access_token"],
        "Content-Type": "application/json",
    }
    try:
        conn.request(method, path, json.dumps(body) if body else None, headers)
        res = conn.getresponse()
        data = res.read()
        if not 200 <= res.status < 300:
            raise RuntimeError(f"{method} {path.split('?')[0]} returned {res.status}")
        return data
    finally:
        conn.close()


def api(path, method="GET", body=None):
    return json.loads(request("/api/v1/" + path, method, body) or b"null")


def save(path, data):
    tmp = path.with_suffix(".tmp")
    tmp.write_bytes(data)
    tmp.replace(path)


def sync():
    managed = json.loads(state.read_text()) if state.exists() else {}
    current = api("watch")
    wanted = set()
    for group, watches in groups.items():
        if group not in tags:
            tags[group] = api("tag", "POST", {"title": group})["uuid"]
        for title, watch in watches.items():
            url = watch["url"]
            uid = managed.get(url)
            interval = watch["interval"]
            unit = {"m": "minutes", "h": "hours", "d": "days"}[interval[-1]]
            fields = {
                "title": title,
                "tags": [tags[group]],
                "fetch_backend": "html_webdriver" if watch["browser"] else "html_requests",
                "time_between_check_use_default": False,
                "time_between_check": {unit: int(interval[:-1])},
                "paused": False,
            }
            if watch["selector"] is not None:
                fields["include_filters"] = [watch["selector"]]
            if uid not in current:
                if any(w["url"] == url for w in current.values()):
                    raise RuntimeError(f"Existing unmanaged watch for {title}")
                uid = api("watch", "POST", dict(fields, url=url))["uuid"]
                managed[url] = uid
                save(state, json.dumps(managed).encode())
            else:
                previous = api("watch/" + uid)
                if any(previous.get(k) != v for k, v in fields.items()):
                    api("watch/" + uid, "PUT", fields)
            wanted.add(url)
    for url, uid in managed.items():
        if url not in wanted and uid in current and not current[uid]["paused"]:
            api("watch/" + uid, "PUT", {"paused": True})


for attempt in range(45):
    try:
        settings = json.loads(Path("changedetection.json").read_text())["settings"]["application"]
        tags = {t["title"]: uid for uid, t in api("tags").items()}
        break
    except (FileNotFoundError, ConnectionError, json.JSONDecodeError):
        if attempt == 44:
            raise
        time.sleep(1)

if sys.argv[2] == "sync":
    sync()

if manifest["rss"]:
    for group in groups:
        key = hashlib.sha256(group.encode()).hexdigest()
        feed = request(f"/rss/tag/{tags[group]}?token={settings['rss_access_token']}")
        save(Path("/run/changeio-rss") / (key + ".xml"), feed)