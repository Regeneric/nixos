import json
import shutil
import subprocess
import sys

import gi

gi.require_version("UDisks", "2.0")
from gi.repository import GLib, UDisks

OPTIONS = GLib.Variant("a{sv}", {})


def prop(obj, key):
    return obj.get_cached_property(key).unpack()


def hidden(block):
    return prop(block, "HintIgnore") or prop(block, "HintSystem")


def scan(client):
    objects = client.get_object_manager().get_objects()
    drives, actions = [], {}
    for obj in objects:
        drive = obj.get_drive()
        if not drive or prop(drive, "ConnectionBus") != "usb" or not prop(drive, "MediaAvailable"):
            continue
        disk = client.get_block_for_drive(drive, True)
        if not disk or hidden(disk):
            continue
        path = obj.get_object_path()
        key = f'{path}:{prop(drive, "TimeDetected")}:{prop(drive, "TimeMediaDetected")}'
        power = prop(drive, "CanPowerOff") and not client.get_drive_siblings(drive)
        safe = power or prop(drive, "Ejectable")
        volumes, targets = [], []
        parts = [o for o in objects if o.get_partition() and o.get_block()
                 and prop(o.get_block(), "Drive") == path]
        parts.sort(key=lambda o: prop(o.get_partition(), "Number"))
        for part in parts or [disk.get_object()]:
            block = part.get_block()
            enc = part.get_encrypted()
            clear = client.get_cleartext_block(block) if enc else None
            data = clear or block
            fs = data.get_object().get_filesystem()
            mounts = fs.get_cached_property("MountPoints").get_bytestring_array() if fs else []
            # A USB LUKS mapping may have HintSystem even when its backing partition does not.
            protected = ("/", "/boot", "/home", "/nix", "/storage")
            if hidden(block) or prop(data, "HintIgnore") or any(p in protected for p in mounts):
                safe = False
                continue
            ident = f'{key}:{part.get_object_path()}:{prop(block, "IdUUID")}'
            device = data.get_cached_property("Device").get_bytestring().decode()
            label = prop(data, "HintName") or prop(data, "IdLabel") or device
            fmt = prop(data, "IdType") or "Unknown"
            locked = enc is not None and clear is None
            if locked and fmt == "crypto_LUKS":
                fmt = "LUKS" + prop(block, "IdVersion")
                actions[ident, "unlock"] = enc
            if clear and not mounts:
                actions[ident, "lock"] = enc
            if fs:
                actions[ident, "unmount" if mounts else "mount"] = fs
            size, free, used = prop(data, "Size"), "", -1
            if mounts:
                actions[ident, "open"] = mounts[0]
                try:
                    size, taken, available = shutil.disk_usage(mounts[0])
                    free = GLib.format_size(available)
                    used = round(100 * taken / max(1, size))
                except OSError:
                    pass
            volumes.append(dict(key=ident, label=label, fmt=fmt, size=GLib.format_size(size),
                                free=free, used=used, mounted=bool(mounts), filesystem=bool(fs),
                                unlock=(ident, "unlock") in actions, lock=(ident, "lock") in actions))
            targets.append((fs if mounts else None, enc if clear else None))
        if not volumes:
            continue
        if safe:
            actions[key, "eject"] = (drive, power, targets)
        name = prop(drive, "Model").strip() or "USB storage"
        drives.append(dict(key=key, name=name, eject=bool(safe), volumes=volumes))
    return drives, actions


def perform(client, key, op):
    target = scan(client)[1][key, op]
    if op == "open":
        subprocess.Popen(["thunar", target], stdout=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
    elif op == "mount":
        target.call_mount_sync(OPTIONS)
    elif op == "unmount":
        target.call_unmount_sync(OPTIONS)
    elif op == "lock":
        target.call_lock_sync(OPTIONS)
    elif op == "unlock":
        dialog = subprocess.run(["zenity", "--password", "--title=Unlock USB (LUKS)"],
                                stdout=subprocess.PIPE, stdin=subprocess.DEVNULL)
        if dialog.returncode == 0:
            client.settle()
            scan(client)[1][key, op].call_unlock_sync(dialog.stdout.removesuffix(b"\n").decode(), OPTIONS)
    elif op == "eject":
        drive, power, targets = target
        for fs, enc in targets:
            if fs:
                fs.call_unmount_sync(OPTIONS)
            if enc:
                enc.call_lock_sync(OPTIONS)
        if power:
            drive.call_power_off_sync(OPTIONS)
        else:
            drive.call_eject_sync(OPTIONS)
        subprocess.run(["notify-send", "USB storage", "Safe to remove the device."])


def main():
    client = UDisks.Client.new_sync()
    loop = GLib.MainLoop()
    previous = None

    def refresh(*_, done=False, error=""):
        nonlocal previous
        drives = scan(client)[0]
        if done or previous != drives:
            print(json.dumps(dict(drives=drives, done=done, error=error)), flush=True)
            previous = drives
        return True

    def request(*_):
        line = sys.stdin.readline()
        if not line:
            loop.quit()
            return False
        error = ""
        try:
            perform(client, *json.loads(line))
        except KeyError:
            error = "Device changed. Try again."
        except (GLib.Error, OSError) as exc:
            error = str(exc)
        client.settle()
        return refresh(done=True, error=error)

    client.connect("changed", refresh)
    GLib.io_add_watch(sys.stdin, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP, request)
    GLib.timeout_add_seconds(30, refresh)
    refresh()
    loop.run()


if __name__ == "__main__":
    main()