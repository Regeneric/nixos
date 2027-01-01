import json
import os
import re
import stat
import sys
import tempfile
import time
from pathlib import Path

root = Path.home() / ".steam/root"


def running():
    for path in Path("/proc").glob("[0-9]*/comm"):
        try:
            if path.stat().st_uid == os.getuid() and path.read_bytes() == b"steam\n":
                return True
        except (FileNotFoundError, PermissionError, ProcessLookupError):
            continue
    return False


def quote(value):
    return json.dumps(value, ensure_ascii=False)


def render(fields, indent):
    result = ""
    for key, value in fields.items():
        result += indent + quote(key)
        if isinstance(value, dict):
            result += "\n" + indent + "{\n"
            result += render(value, indent + "\t")
            result += indent + "}\n"
        else:
            result += "\t\t" + quote(value) + "\n"
    return result


def patch(text, store, changes):
    parts = re.split(r'("(?:[^"\\]|\\.)*"|[{}])', text, flags=re.S)
    if len(parts) < 5 or any(p.strip() for p in parts[::2]) or parts[1] != quote(store):
        raise ValueError(f"Unexpected VDF format in {store}")

    def edit(i, fields, indent):
        if parts[i] != "{":
            raise ValueError("Expected VDF section")
        pending = {k.lower(): (k, v) for k, v in fields.items()}
        managed = set(pending)
        i += 2
        while parts[i] != "}":
            if not parts[i].startswith('"'):
                raise ValueError("Expected VDF key")
            key = parts[i][1:-1].lower()
            if key in managed and key not in pending:
                raise ValueError("Duplicate managed VDF key")
            _, value = pending.pop(key, (None, None))
            i += 2
            if parts[i] == "{":
                i = edit(i, {} if value is None else value, indent + "\t")
            elif parts[i].startswith('"') and not isinstance(value, dict):
                if value is not None and key not in ("config", "priority"):
                    parts[i] = quote(value)
                i += 2
            else:
                raise ValueError("Unexpected VDF value")

        if pending:
            parts[i - 1] = parts[i - 1].rstrip(" \t")
            parts[i] = render(dict(pending.values()), indent + "\t") + indent + "}"
        return i + 2

    end = edit(3, {"Software": {"Valve": {"Steam": changes}}}, "")
    if end != len(parts):
        raise ValueError("Unexpected data after VDF root")
    return "".join(parts)


def save(path, before, after):
    if before == after:
        return

    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        staged = Path(tmp.name)
        try:
            tmp.write(after)
            tmp.flush()
            os.fsync(tmp.fileno())
            staged.chmod(stat.S_IMODE(path.stat().st_mode))
            if running() or path.read_bytes() != before:
                raise RuntimeError("Steam started or settings changed. Retry sync.")
            os.replace(staged, path)
        finally:
            staged.unlink(missing_ok=True)
    print(f"Updated {path.name}")


def main():
    games = json.loads(Path(sys.argv[1]).read_text())
    while running():
        time.sleep(5)

    accounts = list(root.glob("userdata/[0-9]*/config/localconfig.vdf"))
    if len(accounts) != 1:
        raise SystemExit("Expected exactly one Steam account")

    apps, tools = {}, {}
    for game in games:
        app = str(game["appId"])
        apps[app] = {"LaunchOptions": game["launchOptions"]}
        if game["proton"] is not None:
            tools[app] = {"name": game["proton"], "config": "", "priority": "250"}

    files = [(accounts[0], "UserLocalConfigStore", {"apps": apps})]
    if tools:
        files.append((root / "config/config.vdf", "InstallConfigStore",
                      {"CompatToolMapping": tools}))

    updates = []
    for path, store, changes in files:
        if path.is_symlink() or not path.is_file():
            raise SystemExit(f"Unexpected Steam file: {path.name}")
        before = path.read_bytes()
        after = patch(before.decode(), store, changes).encode()
        updates.append((path, before, after))

    for update in updates:
        save(*update)


if __name__ == "__main__":
    main()