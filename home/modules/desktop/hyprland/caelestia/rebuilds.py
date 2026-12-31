import datetime
import json
import os
import sqlite3
import subprocess
import sys
from pathlib import Path

HISTORY = Path("/nix/var/hkk-rebuilds.json")


def notify():
    event = json.loads(HISTORY.read_text())["latest"]
    seen = Path(os.environ["XDG_RUNTIME_DIR"]) / "hkk-rebuild-seen"
    stamp = event["finished"]
    if seen.exists() and seen.read_text() == stamp:
        return

    number = event["generation"]
    minutes, seconds = divmod(event["seconds"], 60)
    title = f"Switch to #{number} complete" if event["status"] == "complete" else "System unchanged"
    body = f"Rebuild time · {minutes}m {seconds:02d}s"
    if Path("/run/current-system/kernel").resolve() != Path("/run/booted-system/kernel").resolve():
        body += "\nKernel update pending · Restart required"

    subprocess.run(["notify-send", "-a", "System", "-i", "emblem-ok", title, body], check=True)
    seen.write_text(stamp)


def estimate():
    paths = subprocess.run(
        ["nix-store", "--gc", "--print-dead"],
        capture_output=True, text=True, check=True, timeout=120
    ).stdout.splitlines()
    with sqlite3.connect("file:/nix/var/nix/db/db.sqlite?mode=ro", uri=True) as db:
        db.execute("PRAGMA temp_store=MEMORY")
        db.execute("CREATE TEMP TABLE dead(path TEXT PRIMARY KEY)")
        db.executemany("INSERT OR IGNORE INTO dead VALUES (?)", ((p,) for p in paths))
        total, = db.execute("SELECT SUM(narSize) FROM ValidPaths JOIN dead USING(path)").fetchone()
    print(json.dumps({
        "size": f"{(total or 0) / 2**30:.2f} GiB",
        "time": datetime.datetime.now().strftime("%H:%M"),
    }))


if __name__ == "__main__":
    if sys.argv[1:] == ["notify"]:
        notify()
    elif sys.argv[1:] == ["estimate"]:
        estimate()