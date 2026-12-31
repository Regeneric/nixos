import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path.home() / "Projects"
SKIP = {"node_modules", "vendor", "target", "build", "result", "__pycache__"}
FLAKE = re.compile(r"""^\s*use\s+flake\s+['"]?/etc/nixos#([\w.-]+)""", re.M)


def projects():
    for folder, dirs, files in os.walk(ROOT):
        dirs[:] = sorted(d for d in dirs if not d.startswith(".") and d not in SKIP)
        if ".envrc" not in files:
            continue

        project = Path(folder)
        envrc = project / ".envrc"
        try:
            if envrc.is_symlink() or not envrc.is_file():
                continue
            with envrc.open(errors="replace") as stream:
                match = FLAKE.search(stream.read(16384))
        except OSError:
            continue

        yield {
            "name": project.name,
            "path": str(project.relative_to(ROOT)),
            "shell": match[1] if match else "direnv",
        }


def launch(relative):
    project = (ROOT / relative).resolve()
    envrc = project / ".envrc"
    if not project.is_relative_to(ROOT.resolve()) or envrc.is_symlink() or not envrc.is_file():
        raise ValueError("Project unavailable")

    subprocess.run(["direnv", "exec", ".", "codium", str(project)], cwd=project, check=True)


if __name__ == "__main__":
    if len(sys.argv) == 1:
        print(json.dumps(list(projects())))
    else:
        try:
            launch(sys.argv[1])
        except (OSError, ValueError, subprocess.CalledProcessError):
            subprocess.run(["notify-send", "Projects", "Check .envrc, direnv allow and VSCodium."])
            sys.exit(1)