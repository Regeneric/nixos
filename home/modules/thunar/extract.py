import os
import resource
import stat
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

MAX_ENTRIES = 10_000
MAX_BYTES = 2 * 1024**3


def unpack():
    resource.setrlimit(resource.RLIMIT_AS, (768 * 1024**2,) * 2)
    resource.setrlimit(resource.RLIMIT_CPU, (120, 120))
    remaining = MAX_BYTES

    with (zipfile.ZipFile("/input") if zipfile.is_zipfile("/input")
          else tarfile.open("/input", "r:*", stream=True)) as archive:
        zipped = isinstance(archive, zipfile.ZipFile)
        entries = archive.infolist() if zipped else archive

        for index, item in enumerate(entries, 1):
            if index > MAX_ENTRIES:
                raise ValueError("Too many entries")

            if zipped:
                name, size, folder = item.orig_filename, item.file_size, item.is_dir()
                kind = stat.S_IFMT(item.external_attr >> 16)
                if item.flag_bits & 1 or kind not in (0, stat.S_IFDIR if folder else stat.S_IFREG):
                    raise ValueError("Encrypted or unsupported ZIP entry")
            else:
                name, size, folder = item.name, item.size, item.isdir()
                if not folder and not item.isfile():
                    raise ValueError("Links and special files are blocked")

            path = Path(name)
            if (path.is_absolute() or ".." in path.parts or len(path.parts) > 32
                    or "\\" in name or ":" in name or "\x00" in name):
                raise ValueError("Unsafe path")

            if folder:
                path.mkdir(parents=True, exist_ok=True)
                continue

            if not path.parts or not 0 <= size <= remaining:
                raise ValueError("Invalid file or size limit exceeded")

            path.parent.mkdir(parents=True, exist_ok=True)
            source = archive.open(item) if zipped else archive.extractfile(item)
            with source, path.open("xb") as target:
                while chunk := source.read(1024**2):
                    remaining -= len(chunk)
                    if remaining < 0:
                        raise ValueError("Size limit exceeded")
                    target.write(chunk)
                if target.tell() != size:
                    raise ValueError("Invalid file size")


def extract(path):
    if path.is_symlink() or not path.is_file():
        raise ValueError("Select one regular archive")
    dest = path.with_name(path.name + ".extracted")
    if os.path.lexists(dest):
        raise ValueError("Destination already exists")

    with tempfile.TemporaryDirectory(dir=path.parent, prefix=".extract-") as tmp:
        out = Path(tmp) / "data"
        out.mkdir(mode=0o700)
        subprocess.run([
            "bwrap", "--unshare-all", "--die-with-parent", "--new-session",
            "--cap-drop", "ALL", "--clearenv", "--dev", "/dev",
            "--ro-bind", "/nix/store", "/nix/store",
            "--ro-bind", str(path), "/input",
            "--ro-bind", __file__, "/worker.py",
            "--bind", str(out), "/output", "--chdir", "/output",
            sys.executable, "-IB", "/worker.py", "--worker",
        ], check=True, timeout=300, stdin=subprocess.DEVNULL)
        subprocess.run([
            "mv", "--no-copy", "--update=none-fail", "-T", "--", str(out), str(dest)
        ], check=True)
    return dest


if __name__ == "__main__":
    os.umask(0o077)
    if sys.argv[1:] == ["--worker"]:
        unpack()
    else:
        try:
            result = extract(Path(sys.argv[1]).absolute())
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            message = str(error) if isinstance(error, (ValueError, OSError)) else (
                "Extraction failed. Check the archive, sandbox and limits (10,000 entries, 2 GiB)."
            )
            subprocess.run(["zenity", "--error", "--no-markup", "--title=Secure extract",
                            "--text", message])
            sys.exit(1)
        subprocess.run(["notify-send", "Secure extract", "--", result.name])