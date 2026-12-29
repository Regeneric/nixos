"""Coordinate explicit launches and automatic Steam detection in one user service."""
import asyncio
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


class Controller:
    def __init__(self, cli, delay):
        self.cli = cli
        self.delay = delay
        self.loop = asyncio.get_running_loop()
        self.processes = {}
        self.timer = None
        self.owned = False
        self.enabled = False

    def ipc(self, action):
        try:
            return subprocess.check_output(
                [self.cli, "shell", "ipc", "gameMode", action], text=True, timeout=2
            ).strip()
        except (OSError, subprocess.SubprocessError) as error:
            print(f"Caelestia IPC: {error}", file=sys.stderr)
            return None

    def add(self, key):
        if key in self.processes:
            return self.enabled
        pid = key[1]
        try:
            if key[0] is not None and os.stat(f"/proc/{pid}").st_uid != os.getuid():
                return False
            fd = os.pidfd_open(pid)
        except (OSError, OverflowError):
            return False
        if self.timer:
            self.timer.cancel()
            self.timer = None
        self.processes[key] = fd
        self.loop.add_reader(fd, self.remove, key)
        if not self.enabled:
            state = self.ipc("isEnabled")
            if state == "false" and self.ipc("enable") is not None:
                self.owned = True
                self.enabled = True
            elif state == "true":
                self.enabled = True
        return self.enabled

    def remove(self, key):
        fd = self.processes.pop(key, None)
        if fd is None:
            return
        self.loop.remove_reader(fd)
        os.close(fd)
        if not self.processes:
            self.timer = self.loop.call_later(self.delay, self.finish)

    def finish(self):
        self.timer = None
        if self.owned:
            self.ipc("disable")
        self.owned = self.enabled = False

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
        if self.timer:
            self.timer.cancel()
        self.finish()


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