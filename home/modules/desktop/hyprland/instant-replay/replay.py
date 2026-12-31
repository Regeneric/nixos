"""Per-session controller. Only the daemon owns the encoder and the IPC socket."""
import asyncio
import json
import os
import re
import signal
import socket
import subprocess as sp
import sys
import time
from datetime import datetime
from pathlib import Path

run = Path(os.environ["XDG_RUNTIME_DIR"]) / "hkk-replay"
control = run / "control"
ipc = run / "gsr.sock"
cfg = json.loads((Path(os.getenv("XDG_CONFIG_HOME", Path.home() / ".config"))
                  / "hkk/instant-replay.json").read_text())
out = Path(cfg["directory"])


def locked():
    try:
        path = run.parent / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / ".socket.sock"
        with socket.socket(socket.AF_UNIX) as s:
            s.settimeout(0.5)
            s.connect(str(path))
            s.sendall(b"j/locked")
            return json.loads(s.makefile("rb").read())["locked"] is not False
    except (OSError, KeyError, ValueError):
        return True


def steam_name(app):
    home = Path(os.getenv("XDG_DATA_HOME", Path.home() / ".local/share"))
    roots = [home / "Steam", Path.home() / ".steam/steam"]
    for root in roots.copy():
        try:
            text = (root / "steamapps/libraryfolders.vdf").read_text(errors="replace")
        except OSError:
            continue
        roots.extend(Path(p) for p in re.findall(r'(?im)^\s*"path"\s+"(/[^"]+)"', text))
        break
    for root in dict.fromkeys(roots):
        manifest = root / "steamapps" / f"appmanifest_{app}.acf"
        try:
            text = manifest.read_text(errors="replace")
        except OSError:
            continue
        match = re.search(r'(?im)^\s*"name"\s+"([^"]+)"', text)
        if match:
            name = re.sub(r"[^a-z0-9]", "", match[1].lower())[:80]
            if name:
                return name
    return "steam_" + app


def game():
    rules = cfg["naming"]
    fallback = rules["fallback"]
    if not rules["enable"]:
        return fallback
    try:
        def hypr(what):
            return json.loads(sp.check_output(["hyprctl", "-j", what], timeout=1))
        mon = next(m for m in hypr("monitors") if m["name"] == cfg["monitor"])
        ws = mon["specialWorkspace"].get("id") or mon["activeWorkspace"]["id"]
        windows = [w for w in hypr("clients") if w["monitor"] == mon["id"]
                   and w["mapped"] and not w["hidden"] and w["workspace"]["id"] == ws]
        w = min(windows, key=lambda x: (x["fullscreen"] != 2, x["focusHistoryID"] if x["focusHistoryID"] >= 0 else 99999))
        classes = [w["class"], w["initialClass"]]
        proc = Path("/proc") / str(int(w["pid"]))
        ids = re.findall(r"(?i)steam_app_(\d+)", " ".join(classes))
        if (proc / "environ").exists():
            try:
                ids += re.findall(r"(?:^|\0)Steam(?:AppId|GameId)=(\d+)\0",
                                  (proc / "environ").read_bytes().decode(errors="ignore"))
            except OSError:
                pass
        for app in ids:
            if app in rules["steam"]:
                return rules["steam"][app]
        for name in classes:
            if name in rules["classes"]:
                return rules["classes"][name]
        try:
            args = (proc / "cmdline").read_bytes().decode(errors="replace").split("\0")
            names = [(proc / "comm").read_text().strip(), *args]
            for name in names:
                base = name.replace("\\", "/").split("/")[-1]
                if base in rules["processes"]:
                    return rules["processes"][base]
        except OSError:
            pass
        return next((steam_name(app) for app in ids if app != "0"), fallback)
    except (OSError, ValueError, KeyError, StopIteration, sp.SubprocessError):
        return fallback


def rename(path, prefix):
    src = Path(path)
    if src.parent.resolve() != out.resolve() or not src.is_file() or src.is_symlink():
        raise ValueError("Unexpected output path: " + path)
    stamp = datetime.now().strftime("%Y-%m-%d_%H-%M-%S-%f")
    dest = out / (prefix + "_" + stamp + src.suffix)
    if dest.exists():
        raise FileExistsError(dest)
    src.rename(dest)
    print("Saved", dest, flush=True)
    if os.getenv("DBUS_SESSION_BUS_ADDRESS"):
        try:
            sp.Popen(["notify-send", "-a", "Instant Replay", "Recording saved", dest.name])
        except OSError:
            pass
    return dest


def queue_copy(path):
    try:
        sp.run([
            "systemd-run", "--user", "--collect", "--quiet",
            "--property=Nice=19", "--property=CPUWeight=idle",
            "--property=CPUQuota=100%", "--property=IOSchedulingClass=idle",
            "--property=UMask=0077", os.environ["HKK_REPLAY_COMPRESS"],
            str(path), str(cfg["compression"]["limitMiB"]),
        ], timeout=5, check=True)
    except (OSError, KeyError, sp.SubprocessError) as error:
        print("Could not schedule compression:", error, file=sys.stderr, flush=True)


def microphone(pid, toggle=False):
    """Only touch the recorder's own non-monitor capture stream."""
    def query(kind):
        return json.loads(sp.check_output(["pactl", "-f", "json", "list", kind], timeout=2))
    sources = {s["index"] for s in query("sources") if not s["name"].endswith(".monitor")
               and s["properties"].get("device.class") != "monitor"}
    streams = [s for s in query("source-outputs") if s["source"] in sources
               and str(s["properties"].get("application.process.id")) == str(pid)]
    if len(streams) != 1:
        return None
    stream = streams[0]
    if toggle:
        sp.run(["pactl", "set-source-output-mute", str(stream["index"]), "toggle"],
               check=True, timeout=2)
        return microphone(pid)
    return not stream["mute"]


async def gsr(*args, timeout=10):
    client = await asyncio.create_subprocess_exec("gsr-cli", "-ipc", str(ipc), *args,
                                                  stdout=sp.PIPE)
    try:
        data, _ = await asyncio.wait_for(client.communicate(), timeout)
    except (TimeoutError, asyncio.CancelledError):
        if client.returncode is None:
            client.kill()
        await client.wait()
        raise
    if client.returncode:
        raise RuntimeError("gsr-cli " + args[0] + " failed")
    return data.decode().strip()


class Replay:
    def __init__(self):
        self.wanted = cfg["autoStart"]
        copies = cfg.get("compression", {})
        self.copies = copies.get("enable", False) and copies.get("autoSave", False)
        self.child = self.recording = self.mic = None
        self.pending_lock = self.retry = self.check = 0
        self.ready = self.saving = False
        self.error = ""
        self.busy = asyncio.Lock()

    def blocked(self):
        return cfg["stopOnLock"] and (time.monotonic() < self.pending_lock or locked())

    def status(self):
        return dict(enabled=self.wanted, ready=self.ready, saving=self.saving,
                    recording=self.recording, mic=self.mic, copies=self.copies, error=self.error)

    def publish(self):
        data = json.dumps(self.status())
        if data != getattr(self, "previous", None):
            temp = run / "state.tmp"
            temp.write_text(data)
            temp.replace(run / "state.json")
            self.previous = data

    def report(self, exc):
        self.error = str(exc) or type(exc).__name__
        print(self.error, file=sys.stderr, flush=True)

    async def start(self):
        out.mkdir(mode=0o700, parents=True, exist_ok=True)
        video, buf = cfg["video"], cfg["buffer"]
        audio = "default_output" + ("|default_input" if cfg["audio"]["microphone"] else "")
        if self.blocked():
            return
        ipc.unlink(missing_ok=True)
        self.child = await asyncio.create_subprocess_exec(
            "gpu-screen-recorder", "-w", cfg["monitor"], "-f", str(video["fps"]),
            "-encoder", "gpu", "-k", video["codec"], "-c", video["format"],
            "-bm", "cbr", "-q", str(video["bitrate"]), "-a", audio, "-ac", "opus",
            "-r", str(buf["duration"]), "-replay-storage", buf["storage"], "-o", str(out),
            "-ro", str(out), "-ipc", str(ipc), "-df", "no", "-v", "no")
        self.deadline = time.monotonic() + 12
        self.check = 0
        self.error = ""

    async def finish(self):
        prefix, _ = self.recording
        path = await gsr("stop-replay-recording", timeout=5)
        self.recording = None
        rename(path, prefix)

    async def stop(self):
        p = self.child
        if not p:
            return
        self.ready = False
        if self.recording and p.returncode is None:
            try:
                await self.finish()
            except Exception as exc:
                self.report(exc)
        if p.returncode is None:
            try:
                p.send_signal(signal.SIGINT)
                await asyncio.wait_for(p.wait(), 6)
            except TimeoutError:
                p.kill()
                await p.wait()
            except ProcessLookupError:
                pass
        self.child = self.recording = self.mic = None

    async def tick(self):
        async with self.busy:
            now = time.monotonic()
            if not self.wanted or self.blocked():
                self.retry = 0
                await self.stop()
                return
            if self.child and self.child.returncode is not None:
                self.report(RuntimeError("Recorder exited: " + str(self.child.returncode)))
                await self.stop()
                self.retry = now + 5
            if not self.child:
                if now >= self.retry:
                    self.retry = now + 5
                    await self.start()
                return
            if self.ready and not ipc.exists():
                self.ready = False
            if not self.ready and now >= self.deadline:
                await self.stop()
                raise RuntimeError("Recorder startup timeout")
            if now >= self.check and ipc.exists() and not self.saving:
                self.check = now + (4 if self.ready else 0.5)
                try:
                    self.ready = await gsr("status", timeout=1) == "running"
                except Exception:
                    self.ready = False
                    raise
                if cfg["audio"]["microphone"] and self.ready:
                    try:
                        self.mic = await asyncio.to_thread(microphone, self.child.pid)
                    except (OSError, sp.SubprocessError, ValueError, KeyError):
                        self.mic = None

    async def command(self, args):
        if args == ["status"]:
            return
        if args == ["lock"]:
            if cfg["stopOnLock"]:
                self.pending_lock = time.monotonic() + 2
                await self.tick()
            return
        if self.blocked():
            raise RuntimeError("Session locked")
        self.error = ""
        if args == ["copies"] and cfg.get("compression", {}).get("enable"):
            self.copies = not self.copies
            return
        if args == ["toggle"]:
            self.wanted = not self.wanted
            self.retry = 0
            await self.tick()
            return
        if not self.ready:
            raise RuntimeError("Recorder not ready")
        if len(args) == 2 and args[0] == "save" and int(args[1]) in cfg["shortcuts"]["save"].values():
            if self.saving:
                raise RuntimeError("Already saving")
            self.saving = True
            self.publish()
            try:
                prefix = await asyncio.to_thread(game)
                if self.blocked() or not self.ready:
                    return
                path = rename(await gsr("save-replay", args[1], timeout=30), prefix)
                if self.copies:
                    await asyncio.to_thread(queue_copy, path)
            finally:
                self.saving = False
            return
        async with self.busy:
            if not self.ready or self.blocked():
                raise RuntimeError("Recorder unavailable")
            if args == ["record"]:
                if self.recording:
                    await self.finish()
                else:
                    prefix = await asyncio.to_thread(game)
                    if self.blocked():
                        return
                    await gsr("start-replay-recording")
                    self.recording = (prefix, int(time.time()))
            elif args == ["mic"] and self.mic is not None:
                self.mic = await asyncio.to_thread(microphone, self.child.pid, True)
            else:
                raise ValueError("Invalid command or no independent microphone stream")

    async def handle(self, reader, writer):
        try:
            await self.command(json.loads(await asyncio.wait_for(reader.readline(), 2)))
        except Exception as exc:
            self.report(exc)
        self.publish()
        writer.write(json.dumps(self.status()).encode() + b"\n")
        writer.close()


async def daemon():
    instance = Replay()
    done = asyncio.Event()
    for sig in (signal.SIGINT, signal.SIGTERM):
        asyncio.get_running_loop().add_signal_handler(sig, done.set)
    control.unlink(missing_ok=True)
    async with await asyncio.start_unix_server(instance.handle, path=control):
        try:
            while not done.is_set():
                try:
                    await instance.tick()
                except Exception as exc:
                    instance.report(exc)
                instance.publish()
                await asyncio.sleep(0.5)
        finally:
            instance.wanted = False
            await instance.tick()


if __name__ == "__main__":
    if sys.argv[1:] == ["daemon"]:
        asyncio.run(daemon())
    else:
        with socket.socket(socket.AF_UNIX) as client:
            client.settimeout(40)
            client.connect(str(control))
            client.sendall(json.dumps(sys.argv[1:]).encode() + b"\n")
            print(client.makefile().readline().strip())