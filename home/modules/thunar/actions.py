import hashlib
import os
import shutil
import stat
import subprocess as sp
import sys
import tempfile
from pathlib import Path


def dialog(*args):
    return sp.run(["zenity", *args], text=True, capture_output=True)


def clipboard(text):
    sp.run(["wl-copy", "--type", "text/plain;charset=utf-8"], input=text, text=True, check=True)


def publish(source, target):
    if os.path.lexists(target):
        raise FileExistsError(f"Already exists: {target.name}")
    sp.run(["mv", "-T", "--no-copy", "--update=none-fail", "--",
            str(source), str(target)], check=True)


def photo(source, target):
    from PIL import Image, ImageOps

    with Image.open(source, formats=("JPEG", "PNG", "WEBP")) as img:
        if getattr(img, "is_animated", False):
            raise ValueError("Animated images are not supported.")
        oriented = ImageOps.exif_transpose(img).convert("RGBA")
        clean = Image.new("RGBA", oriented.size)
        clean.paste(oriented)
        if target.suffix.lower() in (".jpg", ".jpeg"):
            rgb = Image.new("RGB", clean.size, "white")
            rgb.paste(clean, mask=clean.getchannel("A"))
            rgb.save(target, quality=95)
        else:
            clean.save(target, lossless=True)


def transform(source, action, extension):
    suffix = {"clean": ".clean" + source.suffix, "convert": ".converted." + extension,
              "compress": ".compressed.mp4", "audio": ".audio.m4a"}[action]
    target = source.with_name(source.stem + suffix)
    if os.path.lexists(target):
        raise FileExistsError(f"Already exists: {target.name}")
    with tempfile.TemporaryDirectory(dir=source.parent, prefix=".thunar-") as work:
        tmp = Path(work) / ("result" + target.suffix)
        if action in ("clean", "convert"):
            photo(source, tmp)
        else:
            opts = (["-map", "0:V:0", "-map", "0:a:0?", "-c:v", "libx264",
                     "-crf", "24", "-preset", "medium", "-pix_fmt", "yuv420p",
                     "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2"] if action == "compress"
                    else ["-map", "0:a:0", "-vn"])
            sp.run(["ffmpeg", "-nostdin", "-v", "error", "-n", "-protocol_whitelist", "file",
                    "-i", str(source), *opts, "-c:a", "aac", "-b:a", "192k",
                    "-movflags", "+faststart", str(tmp)], check=True)
        publish(tmp, target)


def send(source, mount):
    inbox = mount / "imports/paperless"
    if not mount.is_mount() or not inbox.is_dir() or inbox.resolve() != inbox:
        raise ValueError("Paperless import folder unavailable.")
    if source.resolve().is_relative_to(inbox):
        raise ValueError("Already in the Paperless inbox.")
    # Only expose complete files to the consumer on the Btrfs mount.
    with tempfile.TemporaryDirectory(dir=inbox, prefix=".upload-") as staging:
        tmp_path = Path(staging) / "document.part"
        with source.open("rb") as src, tmp_path.open("xb") as tmp:
            shutil.copyfileobj(src, tmp)
            tmp.flush()
            os.fsync(tmp.fileno())
        publish(tmp_path, inbox / source.name)


def main(action, *args):
    if action == "paperless":
        mount, *args = args
    paths = [Path(arg).absolute() for arg in args]
    if action == "path":
        clipboard("\n".join(map(str, paths)))
        return
    if not paths or any(not stat.S_ISREG(p.stat().st_mode) for p in paths):
        raise ValueError("Please select regular files.")
    if action == "sha256":
        checks = []
        for path in paths:
            with path.open("rb") as f:
                checks.append(hashlib.file_digest(f, "sha256").hexdigest())
        text = "\n".join(f"{h}  {p.name}" for h, p in zip(checks, paths))
        result = dialog("--question", "--no-markup", "--title=SHA-256", "--width=640",
                        "--text=" + text, "--ok-label=Copy", "--cancel-label=Close")
        if result.returncode == 0:
            clipboard(checks[0] if len(paths) == 1 else text)
        return
    ext = ""
    if action == "convert":
        result = dialog("--list", "--title=Convert image", "--column=Output format",
                        "PNG", "JPG", "WebP")
        ext = result.stdout.strip().lower()
        if result.returncode or ext not in ("png", "jpg", "webp"):
            return
    for p in paths:
        if action == "paperless":
            send(p, Path(mount))
        else:
            transform(p, action, ext)
    sp.run(["notify-send", "--app-name=Thunar", "Copied to Paperless inbox" if action == "paperless"
            else "Conversion complete", f"{len(paths)} file(s)"], check=False)


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except (OSError, ValueError, sp.SubprocessError) as e:
        dialog("--error", "--no-markup", "--title=Thunar", "--text=" + str(e))
        sys.exit(1)