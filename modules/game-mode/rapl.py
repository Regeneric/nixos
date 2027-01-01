import grp
import os
import select
import socket
import stat
import struct
import sys
from pathlib import Path

counter = Path("/sys/class/powercap/intel-rapl:0/energy_uj")
endpoint = "/run/hkk-game-rapl.sock"


def permissions(grant):
    if counter.with_name("name").read_text().strip() != "package-0":
        raise RuntimeError("Unexpected RAPL domain")

    gid = grp.getgrnam("gamemode").gr_gid
    info = counter.stat()
    mode = stat.S_IMODE(info.st_mode)
    if info.st_uid != 0 or (info.st_gid, mode) not in {
        (0, 0o400), (gid, 0o400), (gid, 0o440)
    }:
        raise RuntimeError("Unexpected RAPL permissions")

    if grant:
        os.chown(counter, -1, gid)
        os.chmod(counter, 0o440)
    else:
        os.chmod(counter, 0o400)
        os.chown(counter, -1, 0)


def watch():
    with socket.socket(fileno=0) as peer:
        creds = peer.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12)
        pid, uid, _ = struct.unpack("iII", creds)
        if uid != os.getuid() or pid <= 0:
            return

        fd = os.pidfd_open(pid)
        try:
            poll = select.poll()
            poll.register(fd, select.POLLIN)
            peer.sendall(b"1")
            poll.poll()
        finally:
            os.close(fd)


def run(command):
    if not command:
        raise SystemExit("Usage: hkk-rapl COMMAND [ARGS...]")

    try:
        with socket.socket(socket.AF_UNIX) as client:
            client.settimeout(5)
            client.connect(endpoint)
            if client.recv(1) != b"1" or not os.access(counter, os.R_OK):
                raise OSError("CPU power unavailable")
    except OSError as error:
        print(f"hkk-rapl: {error}. Launching anyway.", file=sys.stderr)

    os.execvp(command[0], command)


if __name__ == "__main__":
    action = sys.argv[1]
    if action == "run":
        run(sys.argv[2:])
    elif action == "watch":
        watch()
    elif action in ("grant", "restore"):
        permissions(action == "grant")