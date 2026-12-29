import json
import os
import socket
import subprocess
import sys
import time
from pathlib import Path

active = Path(os.environ["RUNTIME_DIRECTORY"]) / "active"


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def hold():
    active.touch()
    units = json.loads(os.environ["GAME_STOP"])
    if units:
        subprocess.run(["systemctl", "stop", *units], stdin=subprocess.DEVNULL, check=True)

    try:
        os.read(0, 1)
    except ConnectionResetError:
        pass


def enter():
    with socket.socket(fileno=3) as listener:
        listener.setblocking(True)
        client, _ = listener.accept()
        with client:
            profile = os.environ["GAME_PROFILE"]
            worker = [sys.executable, "-IB", __file__, "hold"]

            # HoldProfile supports performance and power-saver only.
            if profile == "balanced":
                active.write_text(run("powerprofilesctl", "get"))
                run("powerprofilesctl", "set", profile)
                subprocess.run(worker, stdin=client, check=True)
            else:
                subprocess.run([
                    "powerprofilesctl", "launch", "--profile", profile,
                    "--appid", "hkk-game-mode", "--reason", "Caelestia Game Mode",
                    "--", *worker,
                ], stdin=client, check=True)


def restore_containers():
    units = json.loads(os.environ["GAME_START"])
    if not units:
        return

    for attempt in range(3):
        state = subprocess.run(["systemctl", "is-system-running"],
                               capture_output=True, text=True)
        if state.stdout.strip() == "stopping":
            return

        try:
            run("systemctl", "--job-mode=fail", "start", *units)
            if all(run("systemctl", "is-active", u) == "active" for u in units):
                return
        except subprocess.CalledProcessError:
            if attempt == 2:
                raise
        time.sleep(2)

    raise RuntimeError("Some containers are inactive")


def leave():
    if active.exists():
        previous = active.read_text().strip()
        active.unlink()
        try:
            if previous:
                run("powerprofilesctl", "set", previous)
        finally:
            restore_containers()


if __name__ == "__main__":
    {"enter": enter, "hold": hold, "leave": leave}[sys.argv[1]]()