"""Coordinate explicit launches and automatic Steam detection in one user service."""
import asyncio
import json
import os
import re
import signal
import socket
import struct
from contextlib import suppress
import subprocess
import sys
from pathlib import Path


EVENT = re.compile(rb"^\[[^]]+\]\s+AppID (\d+) (adding|no longer tracking) PID (\d+)\b")


def endpoint():
    return Path(os.environ["XDG_RUNTIME_DIR"]) / "hkk-steam-game-mode" / "control"


def launch(command):
    if not command:
        raise SystemExit("Usage: hkk-game-mode COMMAND [ARGS...]")
    try:
        with socket.socket(socket.AF_UNIX) as client:
            client.settimeout(5)
            client.connect(str(endpoint()))
            if client.recv(1) != b"1":
                raise OSError("Caelestia did not confirm Game Mode")
    except (OSError, KeyError) as error:
        print(f"hkk-game-mode: {error}. Launching anyway.", file=sys.stderr)
    try:
        os.execvp(command[0], command)
    except OSError as error:
        print(f"hkk-game-mode: {error}", file=sys.stderr)
        raise SystemExit(127 if isinstance(error, FileNotFoundError) else 126)


def profile(app):
    default = {"gameMode": True}
    if app is None:
        return default
    root = Path(os.getenv("XDG_CONFIG_HOME", Path.home() / ".config"))
    try:
        games = json.loads((root / "hkk-steam/profiles.json").read_text())
        return next((g["caelestia"] for g in games if g["appId"] == app), default)
    except FileNotFoundError:
        return default
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"Steam profiles: {error}", file=sys.stderr)
        return default


class Controller:
    def __init__(self, cli, delay):
        self.cli = cli
        self.delay = delay
        self.loop = asyncio.get_running_loop()
        self.processes = {}
        self.apps = {}
        self.timers = {}
        self.saved = {}
        self.retry = None

    def ipc(self, target, action):
        return subprocess.check_output(
            [self.cli, "shell", "ipc", target, action], text=True, timeout=2
        ).strip()

    def replay(self, action):
        return json.loads(subprocess.check_output(
            ["hkk-replay", action], text=True, timeout=12
        ))

    def apply(self, name, wanted):
        saved = self.saved.get(name)
        if wanted is None and saved is None:
            return
        if saved and wanted == saved[1]:
            return

        if name == "replay":
            state = self.replay("status")
            current = state["enabled"]
        else:
            target, query = ("gameMode", "isEnabled") if name == "gameMode" else ("notifs", "isDndEnabled")
            current = {"true": True, "false": False}[self.ipc(target, query)]

        if saved and current != saved[1]:
            del self.saved[name]
            if wanted is None:
                return
            saved = None

        before = saved[0] if saved else current
        desired = before if wanted is None else wanted
        if current != desired:
            if name == "replay":
                if not desired and (state["recording"] or state["saving"]):
                    if not self.retry:
                        self.retry = self.loop.call_later(3, self.refresh)
                    return
                if self.replay("toggle")["enabled"] != desired:
                    raise ValueError("Replay did not change state")
            elif name == "gameMode":
                self.ipc("gameMode", "enable" if desired else "disable")
            else:
                self.ipc("notifs", "enableDnd" if desired else "disableDnd")

        if wanted is None:
            self.saved.pop(name, None)
        else:
            self.saved[name] = (before, desired)

    def refresh(self):
        if self.retry:
            self.retry.cancel()
            self.retry = None
        active = list(self.apps.values())
        mode = any(p["gameMode"] for p in active)
        for name in ("gameMode", "dnd", "replay"):
            if name == "gameMode":
                wanted = True if mode else None
            else:
                wanted = next((p[name] for p in reversed(active) if p.get(name) is not None), None)
            try:
                self.apply(name, wanted)
            except (OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
                print(f"{name}: {error}", file=sys.stderr)

    def add(self, key):
        app, pid = key
        if key in self.processes:
            return "gameMode" in self.saved
        try:
            if app is not None and os.stat(f"/proc/{pid}").st_uid != os.getuid():
                return False
            fd = os.pidfd_open(pid)
        except (OSError, OverflowError):
            return False
        if app in self.timers:
            self.timers.pop(app).cancel()
        self.processes[key] = fd
        self.loop.add_reader(fd, self.remove, key)
        if app not in self.apps:
            self.apps[app] = profile(app)
            self.refresh()
        return "gameMode" in self.saved

    def remove(self, key):
        fd = self.processes.pop(key, None)
        if fd is None:
            return
        self.loop.remove_reader(fd)
        os.close(fd)
        app = key[0]
        if not any(other == app for other, _ in self.processes):
            self.timers[app] = self.loop.call_later(self.delay, self.finish, app)

    def finish(self, app):
        self.timers.pop(app)
        del self.apps[app]
        self.refresh()

    def explicit(self, reader, writer):
        try:
            peer = writer.get_extra_info("socket")
            pid, uid, _ = struct.unpack("3i", peer.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
            ok = uid == os.getuid() and self.add((None, pid))
            writer.write(b"1" if ok else b"0")
        finally:
            writer.close()

    def steam(self, line, excluded):
        match = EVENT.match(line)
        if not match:
            return
        app, action, pid = match.groups()
        if int(app) in excluded:
            return
        key = (int(app), int(pid))
        if action == b"adding":
            self.add(key)
        else:
            self.remove(key)

    def close(self):
        for key in list(self.processes):
            self.remove(key)
        for timer in self.timers.values():
            timer.cancel()
        self.apps.clear()
        self.refresh()
        if self.retry:
            self.retry.cancel()


async def follow(controller, tail, *ids):
    excluded = set(map(int, ids))
    log = Path.home() / ".steam/steam/logs/gameprocess_log.txt"
    process = await asyncio.create_subprocess_exec(
        tail, "-n", "0", "-F", "-s", "0.25", str(log),
        stdout=asyncio.subprocess.PIPE, limit=1024 * 1024,
    )
    try:
        async for line in process.stdout:
            controller.steam(line, excluded)
        raise RuntimeError("Steam log reader exited")
    finally:
        if process.returncode is None:
            with suppress(ProcessLookupError):
                process.terminate()
        await process.wait()


async def watch(cli, delay, *steam):
    controller = Controller(cli, int(delay))
    loop = asyncio.get_running_loop()
    done = asyncio.Event()
    for sig in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(sig, done.set)
    path = endpoint()
    path.unlink(missing_ok=True)
    async with await asyncio.start_unix_server(controller.explicit, path=path):
        tasks = [asyncio.create_task(done.wait())]
        if steam:
            tasks.append(asyncio.create_task(follow(controller, *steam)))
        try:
            finished, _ = await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
            for task in finished:
                task.result()
        finally:
            for task in tasks:
                task.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)
            controller.close()


if __name__ == "__main__":
    if sys.argv[1] == "run":
        launch(sys.argv[2:])
    else:
        asyncio.run(watch(*sys.argv[2:]))