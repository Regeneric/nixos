import json
import re
import sys
from pathlib import Path


def read(path, limit):
    if path.is_symlink() or not path.is_file():
        return ""
    with path.open(errors="replace") as stream:
        return stream.read(limit)


def lookup(pid):
    proc = Path("/proc") / str(pid)
    project = (proc / "cwd").readlink()
    args = (proc / "cmdline").read_bytes()
    if b"/hkk/vscodium/" not in args or bytes(project) not in args:
        return None

    envrc = read(project / ".envrc", 16384)
    match = re.search(r"""^\s*use\s+flake\s+['"]?/etc/nixos#([\w.-]+)['"]?(?=\s|$)""", envrc, re.M)
    if not match:
        return None

    cache = read(project / "build/CMakeCache.txt", 262144)
    target = re.search(r"^PICO_PLATFORM:\w+=([\w.-]+)$", cache, re.M)
    return {
        "name": match[1],
        "project": str(project),
        "folder": project.name,
        "target": target[1] if target else "",
    }


try:
    print(json.dumps(lookup(int(sys.argv[1]))))
except (OSError, ValueError):
    print("null")