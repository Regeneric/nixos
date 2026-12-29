import json
import select
import subprocess
import time
from pathlib import Path

OUT = Path("/run/hkk-peripherals/levels.json")


def mouse():
    for d in Path("/sys/class/power_supply").glob("hidpp_battery_*"):
        if (d / "model_name").read_text().strip() != "PRO X 2":
            continue
        if (d / "online").read_text().strip() == "1":
            charging = (d / "status").read_text().strip() == "Charging"
            return int((d / "capacity").read_text()), charging


def keyboard():
    for d in Path("/sys/class/hidraw").glob("hidraw*/device"):
        if "0003:00003554:0000FA09" not in (d / "uevent").read_text():
            continue
        if not (d / "report_descriptor").read_bytes().startswith(bytes.fromhex("06 02 ff 09 02 a1 01 85 13")):
            continue
        with open("/dev/" + d.parent.name, "r+b", buffering=0) as f:
            for n in (0, 1, 0):
                q = bytes([0x13, 0x4A, n]) + bytes(16)
                f.write(q + bytes([sum(q)]))
                end = time.monotonic() + 1.3
                while (left := end - time.monotonic()) > 0 and select.select([f], [], [], left)[0]:
                    r = f.read(64)
                    if len(r) != 20 or r[0] != 0x13 or r[1] & 127 != 0x4A:
                        continue
                    if sum(r[:19]) % 256 == r[19] and 1 <= r[5] <= 100:
                        return (-1, True) if r[6] & 16 else (r[5], False)


def headphones():
    data = subprocess.check_output(
        ["headsetcontrol", "-d", "03f0:098d", "-b", "-o", "json"], timeout=5
    )
    for device in json.loads(data)["devices"]:
        b = device.get("battery", {})
        if b.get("status") in ("BATTERY_AVAILABLE", "BATTERY_CHARGING"):
            return b.get("level", -1), b["status"] == "BATTERY_CHARGING"


def poll():
    levels = {}
    for read in (mouse, keyboard, headphones):
        try:
            result = read()
            if result is None:
                continue
            level, charging = result
            if charging or 0 <= level <= 100:
                levels[read.__name__] = dict(level=level, charging=charging)
        except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError):
            continue
    return levels


if __name__ == "__main__":
    while True:
        tmp = OUT.with_suffix(".tmp")
        tmp.write_text(json.dumps(poll()))
        tmp.replace(OUT)
        time.sleep(60)