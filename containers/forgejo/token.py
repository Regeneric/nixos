import base64
import json
import os
import signal
import socket
import sys
import time
from http.client import HTTPException, HTTPSConnection
from pathlib import Path
from threading import Event
from urllib.parse import quote
from uuid import uuid4

user = os.environ["FORGEJO_USER"]
password = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_text().rstrip("\r\n")
auth = base64.b64encode(f"{user}:{password}".encode()).decode()
endpoint = "/api/v1/users/" + quote(user, safe="") + "/tokens"
pending = Path(os.environ["STATE_DIRECTORY"]) / "pending"
token = Path(os.environ["RUNTIME_DIRECTORY"]) / "token"


def request(method, path, data=None):
    conn = HTTPSConnection(os.environ["FORGEJO_HOST"], timeout=4)
    try:
        conn.request(method, path, json.dumps(data) if data else None, {
            "Authorization": "Basic " + auth,
            "Content-Type": "application/json",
        })
        response = conn.getresponse()
        body = response.read()
        if method == "GET" and response.status == 200:
            return
        if method == "DELETE" and response.status in (204, 404):
            return
        if method == "POST" and response.status == 201:
            return json.loads(body)["sha1"]
        raise RuntimeError(f"Forgejo {method}: HTTP {response.status}")
    finally:
        conn.close()


def revoke():
    if pending.exists():
        name = quote(pending.read_text(), safe="")
        request("DELETE", endpoint + "/" + name)
        pending.unlink()


stop = Event()
signal.signal(signal.SIGTERM, lambda *_: stop.set())
errors = (OSError, HTTPException, RuntimeError, ValueError, KeyError)
token.write_text("")
try:
    deadline = time.monotonic() + 20
    while True:
        try:
            request("GET", endpoint + "?limit=1")
            break
        except errors:
            if time.monotonic() >= deadline or stop.wait(2):
                raise
    revoke()
    name = "nixos-karakeep-" + str(uuid4())
    pending.write_text(name)
    secret = request("POST", endpoint, {"name": name, "scopes": ["write:repository"]})
    token.write_text(secret)
except errors as error:
    print(f"Forgejo unavailable, using local storage: {error}", file=sys.stderr)

try:
    address = os.environ["NOTIFY_SOCKET"]
    with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sock:
        sock.sendto(b"READY=1", "\0" + address[1:] if address.startswith("@") else address)
    stop.wait()
finally:
    token.unlink(missing_ok=True)
    try:
        revoke()
    except errors as error:
        print(f"Token revocation pending: {error}", file=sys.stderr)
