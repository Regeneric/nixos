import base64
import json
import os
import subprocess
from http.client import HTTPConnection
from pathlib import Path
from urllib.parse import quote

name = os.environ["ADMIN_NAME"]
email = os.environ["ADMIN_EMAIL"]
creds = Path(os.environ["CREDENTIALS_DIRECTORY"])
password = (creds / "password").read_text().rstrip("\r\n")
pending = Path("admin-bootstrap")
prefix = "nixos-forgejo-"


def api(method, path, data=None, secret=password):
    auth = base64.b64encode(f"{name}:{secret}".encode()).decode()
    conn = HTTPConnection(os.environ["API_HOST"], int(os.environ["API_PORT"]), timeout=15)
    try:
        conn.request(method, "/api/v1/" + path, json.dumps(data) if data else None, {
            "Authorization": "Basic " + auth,
            "Content-Type": "application/json",
        })
        response = conn.getresponse()
        body = response.read()
        if not 200 <= response.status < 300:
            raise SystemExit(f"{method} {path}: HTTP {response.status}")
        return json.loads(body) if body else None
    finally:
        conn.close()


if not password:
    raise SystemExit("Empty Forgejo password")

users = subprocess.check_output(["forgejo", "admin", "user", "list"], text=True)
rows = [line.split() for line in users.splitlines() if line.strip()]
if not rows or rows[0][:2] != ["ID", "Username"]:
    raise SystemExit("Unexpected Forgejo user list")

if len(rows) == 1:
    with pending.open("w") as output:
        subprocess.run([
            "forgejo", "admin", "user", "create", "--admin",
            "--username", name, "--email", email, "--must-change-password=false",
            "--random-password", "--random-password-length", "40",
        ], stdout=output, check=True)
elif not any(row[1:3] == [name, email] and row[3:5] == ["true", "true"]
             for row in rows[1:]):
    raise SystemExit("Configured Forgejo administrator not found")

if pending.exists():
    line = pending.read_text().partition("\n")[0]
    start = "generated random password is '"
    if not line.startswith(start) or not line.endswith("'"):
        raise SystemExit("Unexpected Forgejo bootstrap output")
    try:
        api("PATCH", "admin/users/" + quote(name, safe=""),
            {"password": password, "must_change_password": False}, line[len(start):-1])
    except SystemExit:
        # A previous start may have applied the password before stopping.
        api("GET", "user")
    pending.unlink()

wanted = {}
for label in os.environ.get("SSH_KEYS", "").split():
    path = creds / f"ssh-{label}"
    subprocess.run(["ssh-keygen", "-lf", path], stdout=subprocess.DEVNULL, check=True)
    wanted[label] = path.read_text().strip()

if len({tuple(k.split()[:2]) for k in wanted.values()}) != len(wanted):
    raise SystemExit("Duplicate public key")

keys = []
page = 1
while batch := api("GET", f"user/keys?limit=50&page={page}"):
    keys.extend(batch)
    page += 1

for key in keys:
    title = key["title"]
    if not title.startswith(prefix):
        continue
    label = title[len(prefix):]
    if label in wanted and key["key"].split()[:2] == wanted[label].split()[:2]:
        del wanted[label]
    else:
        api("DELETE", f"user/keys/{key['id']}")

for label, key in wanted.items():
    api("POST", "user/keys", {"title": prefix + label, "key": key})