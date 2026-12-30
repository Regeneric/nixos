import base64
import json
import os
import sys
from http.client import HTTPSConnection
from pathlib import Path
from urllib.parse import quote
from uuid import uuid4

user = os.environ["FORGEJO_USER"]
password = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_text().rstrip("\r\n")
auth = base64.b64encode(f"{user}:{password}".encode()).decode()
endpoint = "/api/v1/users/" + quote(user, safe="") + "/tokens"
pending = Path(os.environ["STATE_DIRECTORY"]) / "pending"
token = Path(os.environ["RUNTIME_DIRECTORY"]) / "token"


def request(method, path, data=None):
    conn = HTTPSConnection(os.environ["FORGEJO_HOST"], timeout=15)
    try:
        conn.request(method, path, json.dumps(data) if data else None, {
            "Authorization": "Basic " + auth,
            "Content-Type": "application/json",
        })
        response = conn.getresponse()
        body = response.read()
        if method == "DELETE" and response.status in (204, 404):
            return
        if method == "POST" and response.status == 201:
            return json.loads(body)["sha1"]
        raise SystemExit(f"Forgejo {method}: HTTP {response.status}")
    finally:
        conn.close()


def revoke():
    token.unlink(missing_ok=True)
    if pending.exists():
        name = quote(pending.read_text(), safe="")
        request("DELETE", endpoint + "/" + name)
        pending.unlink()


revoke()
if sys.argv[1] == "start":
    name = "nixos-karakeep-" + str(uuid4())
    pending.write_text(name)
    secret = request("POST", endpoint, {"name": name, "scopes": ["write:repository"]})
    token.write_text(secret)