import fcntl
import os
import subprocess as sp
import sys
import tempfile
from pathlib import Path


def compress(src, limit):
    folder = src.parent / "compressed"
    folder.mkdir(mode=0o700, exist_ok=True)
    if folder.is_symlink() or src.is_symlink() or not src.is_file():
        raise ValueError("Invalid replay path")

    target = folder / (src.stem + ".mp4")
    with (folder / ".queue").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        duration = float(sp.check_output([
            "ffprobe", "-v", "error", "-show_entries", "format=duration",
            "-of", "csv=p=0", str(src),
        ]))
        if duration <= 0:
            raise ValueError("Missing clip duration")

        with tempfile.TemporaryDirectory(dir=folder) as tmp:
            output = Path(tmp) / "clip.mp4"
            for factor in (0.94, 0.82):
                rate = int(limit * 8 * factor / duration) - 96000
                if rate < 80000:
                    raise ValueError("Size limit too small")

                width = 1280 if rate >= 700000 else 854
                scale = f"scale=w='min({width},iw)':h=-2:force_original_aspect_ratio=decrease:force_divisible_by=2"
                sp.run([
                    "ffmpeg", "-nostdin", "-v", "error", "-y",
                    "-threads", "2", "-filter_threads", "1", "-i", str(src),
                    "-map", "0:V:0", "-map", "0:a:0?", "-map_chapters", "-1",
                    "-vf", "fps=30," + scale, "-pix_fmt", "yuv420p",
                    "-c:v", "libx264", "-threads:v", "2", "-preset", "veryfast",
                    "-crf", "23", "-maxrate", str(rate), "-bufsize", str(rate // 2),
                    "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", str(output),
                ], check=True)
                if 0 < output.stat().st_size <= limit:
                    os.link(output, target)
                    return target
    raise ValueError("Compressed copy exceeds the size limit")


if __name__ == "__main__":
    try:
        print(compress(Path(sys.argv[1]), int(sys.argv[2]) * 1024**2))
    except (OSError, ValueError, sp.SubprocessError) as error:
        print(error, file=sys.stderr)
        sp.run(["notify-send", "-a", "Instant Replay", "Could not compress clip", "Original preserved"])
        sys.exit(1)