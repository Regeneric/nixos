import base64
import http.client
import json
import os
import sys
from pathlib import Path
from urllib.parse import urlsplit

base = urlsplit(sys.argv[1])
wanted = json.loads(Path(sys.argv[2]).read_text())
state = Path(os.environ["STATE_DIRECTORY"]) / "managed.json"
managed = json.loads(state.read_text()) if state.exists() else {}
login = os.environ["ADMIN_USERNAME"] + ":" + os.environ["ADMIN_PASSWORD"]
auth = "Basic " + base64.b64encode(login.encode()).decode()


def api(method, path="", **fields):
    client = http.client.HTTPSConnection if base.scheme == "https" else http.client.HTTPConnection
    conn = client(base.hostname, base.port, timeout=60)
    try:
        headers = {"Authorization": auth, "Content-Type": "application/json"}
        body = json.dumps(fields) if fields else None
        conn.request(method, "/v1/feeds" + path, body, headers)
        response = conn.getresponse()
        if response.status in (401, 403):
            print(f"Miniflux: HTTP {response.status}, check credentials", file=sys.stderr)
            sys.exit(77)
        if not 200 <= response.status < 300:
            sys.exit(f"Miniflux {method} {path}: HTTP {response.status}")
        return json.loads(response.read() or b"null")
    finally:
        conn.close()


def save():
    tmp = state.with_suffix(".tmp")
    tmp.write_text(json.dumps(managed))
    tmp.replace(state)


feeds = {f["feed_url"]: f for f in api("GET")}
for title, url in wanted.items():
    feed = feeds.get(url)
    if feed is None:
        feed = {"id": api("POST", feed_url=url)["feed_id"]}
    if feed.get("title") != title or feed.get("disabled"):
        api("PUT", f'/{feed["id"]}', title=title, disabled=False)
    managed[url] = feed["id"]
    save()

for url in set(managed) - set(wanted.values()):
    feed_id = managed[url]
    feed = feeds.get(url)
    if feed and feed["id"] == feed_id and not feed["disabled"]:
        api("PUT", f"/{feed_id}", disabled=True)
    del managed[url]
    save()