import datetime
import json
import os
import platform
import re
import socket
import sqlite3
import subprocess
import sys
import time
from pathlib import Path

PROFILES = Path("/nix/var/nix/profiles")
CURRENT = Path("/run/current-system")
BOOTED = Path("/run/booted-system")


def run(*args, timeout=10):
    result = subprocess.run(args, capture_output=True, text=True, errors="replace",
                            check=True, timeout=timeout, env={**os.environ, "NO_COLOR": "1"})
    return result.stdout.strip()


def services(user):
    scope = "--user" if user else "--system"
    units = run("systemctl", scope, "list-units", "--type=service", "--state=active,failed",
                "--no-pager", "--output=json")
    return {row["unit"]: row["active"] for row in json.loads(units)}


def service_info(unit, user):
    name = unit.removesuffix(".service")
    if not user and name.startswith("container@"):
        return {"kind": "Container", "name": name.removeprefix("container@")}
    return {"kind": "User" if user else "System", "name": name}


def transitions(states, known):
    # reset-failed or stopping a unit does not establish that it is healthy.
    for unit, state in states.items():
        if state == "failed" and unit not in known:
            yield unit, True
        elif state == "active" and unit in known:
            yield unit, False


def watch():
    state = Path(os.environ["XDG_RUNTIME_DIR"]) / "caelestia-health.json"
    try:
        known = json.loads(state.read_text())
    except (OSError, ValueError):
        known = {"system": [], "user": []}
    while True:
        for scope in ("system", "user"):
            user = scope == "user"
            try:
                current = services(user)
            except (OSError, ValueError, subprocess.SubprocessError):
                continue
            for unit, failed in transitions(current, known[scope]):
                service = service_info(unit, user)
                try:
                    run("notify-send", "--app-name=System", "--icon=dialog-warning" if failed
                        else "--icon=emblem-ok", "Service failed" if failed else "Service recovered",
                        f"{service['kind']} · {service['name']}")
                except (OSError, subprocess.SubprocessError):
                    continue
                if failed:
                    known[scope].append(unit)
                else:
                    known[scope].remove(unit)
                tmp = state.with_suffix(".tmp")
                tmp.write_text(json.dumps(known))
                tmp.replace(state)
        time.sleep(15)


def store_size():
    try:
        with sqlite3.connect("file:/nix/var/nix/db/db.sqlite?mode=ro", uri=True, timeout=1) as db:
            size, = db.execute("SELECT SUM(narSize) FROM ValidPaths").fetchone()
            return f"{size / 2**30:.1f} GiB"
    except (sqlite3.Error, TypeError):
        return "Unavailable"


def snapshots(directory):
    try:
        return str(sum(item.name.isdigit() for item in (Path(directory) / ".snapshots").iterdir()))
    except OSError:
        return "-"


def overview():
    current, booted = CURRENT.resolve(), BOOTED.resolve()
    data = {"host": socket.gethostname(), "kernel": platform.release(),
            "pending": (CURRENT / "kernel").resolve() != (BOOTED / "kernel").resolve(),
            "generation": "-", "booted": "-", "created": "-", "generations": [],
            "store": store_size(), "root": snapshots("/"), "home": snapshots("/home"),
            "containers": snapshots("/var/lib/nixos-containers"), "failed": []}
    for path in PROFILES.glob("system-*-link"):
        match = re.fullmatch(r"system-(\d+)-link", path.name)
        if not match or not path.is_symlink():
            continue
        try:
            stamp = datetime.datetime.fromtimestamp(path.lstat().st_mtime)
            target = path.resolve(strict=True)
        except OSError:
            continue
        number = int(match[1])
        date = stamp.strftime("%Y-%m-%d  %H:%M")
        data["generations"].append({"number": number, "date": date})
        if target == current and (data["generation"] == "-" or number > data["generation"]):
            data.update(generation=number, created=date)
        if target == booted and (data["booted"] == "-" or number > data["booted"]):
            data["booted"] = number
    data["generations"].sort(key=lambda row: -row["number"])
    for user in (False, True):
        try:
            data["failed"].extend(service_info(k, user) for k, v in services(user).items() if v == "failed")
        except (OSError, ValueError, subprocess.SubprocessError):
            data["failed"].append({"kind": "User" if user else "System", "name": "Status unavailable",
                                   "unavailable": True})
    return data


def changes(diff):
    rows = []
    for line in re.sub(r"\x1b\[[0-9;]*m", "", diff).splitlines():
        if not line.strip():
            continue
        name, _, detail = line.partition(": ")
        size = re.search(r"(?:^|, )([+-]?\d+(?:\.\d+)?\s*[KMGTPE]?i?B)$", detail)
        versions = detail[:size.start()] if size else detail
        delta = size[1] if size else ""
        if delta and delta[0].isdigit():
            delta = "+" + delta

        before, arrow, after = versions.partition(" → ")
        change = "Updated"
        if arrow and before == "∅":
            change = "Added"
        elif arrow and after == "∅":
            change = "Removed"

        # Keep actual version numbers, including lists of multiple versions.
        version = " → ".join(v for v in (before, after) if v and v not in ("∅", "ε"))
        rows.append({"name": name, "change": change, "size": delta, "version": version})
    return rows


def journal_rows():
    fields = "PRIORITY,SYSLOG_IDENTIFIER,_COMM,_PID,_SYSTEMD_UNIT,_SYSTEMD_USER_UNIT,MESSAGE"
    output = run("journalctl", "--boot", "--no-pager", "--quiet", "-p", "warning",
                 "-n", "60", "--reverse", "--all", "--output=json", "--output-fields=" + fields)
    rows = []
    for line in output.splitlines():
        record = json.loads(line)
        stamp = datetime.datetime.fromtimestamp(int(record["__REALTIME_TIMESTAMP"]) / 1_000_000)
        unit = record.get("_SYSTEMD_USER_UNIT") or record.get("_SYSTEMD_UNIT") or ""
        source = record.get("SYSLOG_IDENTIFIER") or record.get("_COMM") or unit or "System"
        message = record.get("MESSAGE")
        if isinstance(message, list):
            message = (bytes(message).decode(errors="replace") if all(isinstance(n, int) for n in message)
                       else "\n".join(map(str, message)))
        message = str(message or "Message unavailable").strip()
        preview = re.sub(r"/nix/store/[a-z0-9]{32}-[^\s'\x22]*/", "…/", message)
        rows.append({
            "time": stamp.strftime("%H:%M:%S"), "date": stamp.strftime("%Y-%m-%d"),
            "source": source, "unit": unit, "pid": record.get("_PID", ""),
            "level": ("Emergency", "Alert", "Critical", "Error", "Warning")[int(record["PRIORITY"])],
            "preview": " ".join(preview.split()), "message": message,
        })
    return rows


def details(args):
    match args:
        case ["logs"]:
            return journal_rows()
        case ["diff", number] if re.fullmatch("[0-9]+", number):
            old = (PROFILES / f"system-{number}-link").resolve(strict=True)
            diff = run("nix", "--extra-experimental-features", "nix-command", "store",
                       "diff-closures", str(old), str(CURRENT.resolve()), timeout=45)
            return changes(diff)
        case _:
            raise ValueError("Invalid request")


if __name__ == "__main__":
    if sys.argv[1:] == ["watch"]:
        watch()
    elif sys.argv[1:] == ["overview"]:
        print(json.dumps(overview()))
    else:
        try:
            result = details(sys.argv[1:])
            print(json.dumps(result) if isinstance(result, list) else result[:80000])
        except (OSError, ValueError, subprocess.SubprocessError):
            print("Unable to load this view. Check permissions or refresh the generation list.")