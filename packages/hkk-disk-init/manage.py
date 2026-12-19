"""Online maintenance for hkk-disk-init. Invoked by init.sh under its lock."""

import json
import os
import re
import signal
import stat
import subprocess
import sys
import tempfile
from contextlib import contextmanager, redirect_stdout
from pathlib import Path


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def run(*args):
    subprocess.run(args, check=True)


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def sync_dir(directory):
    fd = os.open(directory, os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def write_file(path, data):
    # The temporary file is on the same encrypted filesystem as its destination.
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        os.fchmod(f.fileno(), 0o400)
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    os.replace(f.name, path)
    sync_dir(path.parent)


def sysdev(path):
    info = Path(path).stat()
    require(stat.S_ISBLK(info.st_mode), f"Expected a block device: {path}")
    return Path(f"/sys/dev/block/{os.major(info.st_rdev)}:{os.minor(info.st_rdev)}").resolve(strict=True)


def mapper(d):
    return Path("/dev/mapper") / d["name"]


def check_mapping(path, device):
    slaves = list((sysdev(path) / "slaves").iterdir())
    require(len(slaves) == 1 and slaves[0].resolve() == sysdev(device),
            f"{path} does not map {device}")


@contextmanager
def mount_directory():
    # A failed unmount must never trigger recursive cleanup of a mounted volume.
    path = Path(tempfile.mkdtemp(dir="/run"))
    try:
        yield path
    finally:
        path.rmdir()


@contextmanager
def key_store(image, directory, policy, attach, writable, store_name="disks"):
    """Reuse the live mapping only when its backing loop belongs to this image."""
    require(image.is_file() and not image.is_symlink() and image.stat().st_uid == 0,
            f"Missing or invalid {image}. Run --init first.")
    if os.path.ismount(directory):
        require(store_name == "disks", f"Unexpected live mount of on-demand store: {store_name}")
        source = output("findmnt", "-nro", "SOURCE", "-M", directory)
        loops = output("losetup", "-lnO", "NAME", "-j", image).splitlines()
        require(len(loops) == 1, f"Unexpected loop devices for {image}")
        check_mapping(source, loops[0])
        opts = output("findmnt", "-nro", "OPTIONS", "-M", directory).split(",")
        require("ro" in opts and not directory.is_symlink(), "Expected a read-only key store.")
        if writable:
            run("mount", "-o", "remount,rw,nosuid,nodev,noexec", source, directory)
        try:
            yield directory
        finally:
            if writable:
                run("mount", "-o", "remount,ro,nosuid,nodev,noexec", source, directory)
        return

    # Immediately after --init the initrd mapping need not be active yet.
    name = "hkk-disk-init"
    require(not Path("/dev/mapper", store_name).exists() and not Path("/dev/mapper", name).exists(),
            "Key store mapping exists without the expected mount.")
    require(not output("losetup", "-lnO", "NAME", "-j", image), "Image already in use.")
    with mount_directory() as tmp:
        run(attach, "attach", name, image, "none",
            f"tpm2-device=auto,tpm2-pcrlock={policy},headless=yes,password-cache=no")
        try:
            mode = "rw" if writable else "ro"
            run("mount", "-t", "ext4", "-o", mode + ",nosuid,nodev,noexec", f"/dev/mapper/{name}", tmp)
            try:
                yield Path(tmp)
            finally:
                run("umount", tmp)
        finally:
            run("cryptsetup", "close", name)


def read_manifest(store):
    path = store / "volumes.tsv"
    require(path.is_file() and not path.is_symlink(), "Missing volume manifest.")
    volumes = {}
    for line in path.read_text().splitlines():
        name, device, uuid = line.split("\t")
        require(name not in volumes and uuid, f"Invalid entry for {name}.")
        volumes[name] = (device, uuid)
    return volumes


def save_manifest(store, volumes):
    text = "".join(f"{n}\t{dev}\t{uuid}\n" for n, (dev, uuid) in sorted(volumes.items()))
    write_file(store / "volumes.tsv", text.encode())


def identify(d):
    part = sysdev(d["device"])
    require(part.parent == sysdev(d["diskPath"]), f"Unexpected parent of {d['device']}")
    number = (part / "partition").read_text().strip()
    require(number == str(d["gpt"]["number"]), f"Unexpected partition number on {d['device']}")
    if d["gpt"]["uuid"]:
        require(output("sfdisk", "--part-uuid", d["diskPath"], number).lower() == d["gpt"]["uuid"].lower(),
                f"Wrong PARTUUID for {d['device']}")
    return part


def volume(d):
    identify(d)
    run("cryptsetup", "isLuks", "--type", "luks2", d["device"])
    return d["device"], output("cryptsetup", "luksUUID", d["device"])


def accepts(d, key, slot=None):
    info = key.lstat()
    require(stat.S_ISREG(info.st_mode) and info.st_size == 64 and info.st_uid == 0
            and not (info.st_mode & 0o077), f"Invalid key: {key.name}")
    args = ["cryptsetup", "open", "--test-passphrase", "--type", "luks2",
            "--disable-external-tokens", "--key-file", key]
    if slot is not None:
        args += ["--key-slot", str(slot)]
    result = subprocess.run([*args, d["device"]], stderr=subprocess.DEVNULL)
    require(result.returncode in (0, 2), f"Key test failed for {d['name']}.")
    return result.returncode == 0


def verify_key(store, volumes, d):
    name = d["name"]
    require(volumes.get(name) == volume(d), f"{name}: device or LUKS UUID mismatch")
    require(accepts(d, store / (name + ".key")), f"{name}: key rejected")


def select(plan, disk):
    entries = [d for d in plan if d["disk"] == disk]
    require(entries, f"Unknown or unmanaged disk: {disk}")
    require(set(entries[0]["layout"]) == {d["partition"] for d in entries},
            "Refusing a disk with system, manual or unmanaged partitions.")
    for d in entries:
        require(not d["shared"], "Move the shared Btrfs definition to a remaining device first.")
        require(d["fsType"] in (None, "btrfs", "ext4", "xfs"), "Unsupported filesystem.")
        require(not d["hasContent"] or d["fsType"], "Unsupported Disko content.")
        owner = pool(plan, d)
        require(d["fsType"] or owner, f"No Btrfs group for {d['name']}.")
        require(d["gpt"]["uuid"], "Set an explicit Disko partition UUID first.")
    return sorted(entries, key=lambda d: d["gpt"]["number"])


def pool(plan, d):
    owners = [p for p in plan if d["name"] in p["members"]]
    require(len(owners) <= 1 and not (owners and d["fsType"]),
            f"Ambiguous filesystem definition for {d['name']}.")
    return owners[0] if owners else None


def disk_identity(path):
    dev = sysdev(path)
    info = json.loads(output("lsblk", "-bdJ", "-o", "TYPE,RO,SIZE,SERIAL,WWN", path))["blockdevices"][0]
    require(info["type"] == "disk" and not info["ro"], f"Expected writable disk: {path}")
    require(info["serial"] or info["wwn"] or path.startswith("/dev/disk/by-id/"),
            "A stable disk identity is required.")
    return dev, info


def blank(path):
    require(not json.loads(output("wipefs", "--json", "--output", "TYPE", path))["signatures"],
            f"Existing signature on {path}. Refusing to overwrite it.")
    require(not any((sysdev(path) / "holders").iterdir()), f"{path} is in use.")


def check_empty(path, entries):
    blank(path)
    require(not list(sysdev(path).glob("*/partition")), f"{path} already has partitions.")
    for d in entries:
        require(not os.path.lexists(d["device"]) and not os.path.lexists(mapper(d)),
                f"Existing partition or mapping for {d['name']}.")


def partition_disk(path, entries):
    args = ["sgdisk", "--clear", "--align-end"]
    for d in entries:
        p = d["gpt"]
        i = p["number"]
        if p["alignment"]:
            args.append(f"--set-alignment={p['alignment']}")
        args += [f"--new={i}:{p['start']}:{p['end']}", f"--partition-guid={i}:{p['uuid']}",
                 f"--typecode={i}:{p['type']}", f"--change-name={i}:{p['label']}"]
        args += [f"--attributes={i}:set:{bit}" for bit in p["attributes"]]
    run(*args, path)
    run("udevadm", "settle", "--timeout=60")
    for d in entries:
        identify(d)


def format_args(d):
    require(d["interactive"], "New disks require an interactive recovery password.")
    args = d["formatArgs"]
    if "--type" in args:
        i = args.index("--type")
        require(args[i+1:i+2] == ["luks2"], "Expected LUKS2 in extraFormatArgs.")
        args = args[:i] + args[i+2:]
    require(not any(a.split("=")[0] in ("--header", "--key-file", "-d", "--type") for a in args),
            "Detached headers, key files and alternate LUKS types are unsupported.")
    return args


def signature(path):
    result = subprocess.run(["blkid", "-p", "-s", "TYPE", "-o", "value", path],
                            stdout=subprocess.PIPE, text=True)
    require(result.returncode in (0, 2), f"Cannot identify filesystem on {path}.")
    return result.stdout.strip()


def fs_uuid(path):
    return output("blkid", "-p", "-s", "UUID", "-o", "value", path)


@contextmanager
def mounted_btrfs(device):
    with mount_directory() as tmp:
        run("mount", "-t", "btrfs", "-o", "subvolid=5,nodev,nosuid,noexec", device, tmp)
        try:
            yield Path(tmp)
        finally:
            run("umount", tmp)


def members(mount):
    uuid = output("findmnt", "-nro", "UUID", "-M", mount)
    require(uuid, "Missing mounted Btrfs UUID.")
    return {p.resolve(strict=True) for p in (Path("/sys/fs/btrfs") / uuid / "devices").iterdir()}


def pool_device(store, volumes, owner):
    verify_key(store, volumes, owner)
    dev = mapper(owner)
    check_mapping(dev, owner["device"])
    require(signature(dev) == "btrfs", f"Expected active Btrfs on {dev}.")
    return dev


def provision_fs(d, owner_device):
    dev = mapper(d)
    actual = signature(dev)
    if owner_device:
        with mounted_btrfs(owner_device) as mount:
            if sysdev(dev) not in members(mount):
                require(not actual, f"{dev} already contains a filesystem.")
                run("btrfs", "device", "add", dev, mount)
            require(sysdev(dev) in members(mount) and fs_uuid(dev) == fs_uuid(owner_device),
                    f"Membership verification failed for {dev}.")
        return

    if not actual:
        run("mkfs." + d["fsType"], *d["fsArgs"], dev)
    require(signature(dev) == d["fsType"], f"Unexpected filesystem on {dev}.")
    if d["subvolumes"]:
        with mounted_btrfs(dev) as mount:
            for name in sorted(d["subvolumes"]):
                subvol = mount / name
                require(subvol.resolve().is_relative_to(mount), f"Invalid subvolume: {name}")
                if not subvol.exists():
                    subvol.parent.mkdir(parents=True, exist_ok=True)
                    run("btrfs", "subvolume", "create", subvol)
                output("btrfs", "subvolume", "show", subvol)


def add(store, volumes, d, owner_device, state, checkpoint):
    name = d["name"]
    device = d["device"]
    identify(d)
    if not signature(device):
        require("uuid" not in state, f"Lost LUKS header on {device}.")
        blank(device)
        print(f"Set a recovery password for {name}.")
        run("cryptsetup", "luksFormat", "--type", "luks2", "--verify-passphrase",
            *format_args(d), device)
    identity = volume(d)
    require(state.setdefault("uuid", identity[1]) == identity[1], f"LUKS UUID changed: {name}")
    checkpoint()

    key = store / (name + ".key")
    if not key.exists():
        require(name not in volumes and "enrolled" not in state, f"Lost key for {name}.")
        write_file(key, os.urandom(64))
    if not accepts(d, key):
        require(name not in volumes and "enrolled" not in state, f"Key mismatch: {name}")
        print(f"Confirm the recovery password for {name}.")
        run("cryptsetup", "luksAddKey", "--type", "luks2", "--new-keyfile", key, device)
        require(accepts(d, key), f"New key rejected: {name}")
    state["enrolled"] = True
    checkpoint()

    if not mapper(d).exists():
        flags = ["--allow-discards"] if d["allowDiscards"] else []
        run("cryptsetup", "open", "--key-file", key, *flags, device, name)
    check_mapping(mapper(d), device)
    provision_fs(d, owner_device)
    volumes[name] = identity
    save_manifest(store, volumes)


def recovery_slot(d, key):
    """Require a tested, independent, non-token passphrase before retirement."""
    meta = json.loads(output("cryptsetup", "luksDump", "--dump-json-metadata", d["device"]))
    token_slots = {s for t in meta["tokens"].values() for s in t["keyslots"]}
    choices = [s for s in meta["keyslots"] if s not in token_slots and not accepts(d, key, s)]
    require(choices, f"No independent recovery slot on {d['name']}.")
    slot = choices[0] if len(choices) == 1 else input(f"Recovery slot {choices}: ")
    require(slot in choices, "Invalid recovery slot.")
    print(f"Test the recovery password for {d['name']} (slot {slot}).")
    run("cryptsetup", "open", "--test-passphrase", "--disable-external-tokens",
        "--key-slot", slot, d["device"])
    return slot


def remove(store, volumes, d, owner_device, state, checkpoint):
    name = d["name"]
    dev = mapper(d)
    key = store / (name + ".key")
    device, uuid = volume(d)
    require(state.get("uuid", uuid) == uuid, f"LUKS UUID changed: {name}")
    if not state.get("detached"):
        verify_key(store, volumes, d)
        state["recovery"] = recovery_slot(d, key)
        if dev.exists():
            check_mapping(dev, device)
        if owner_device:
            require(dev.exists(), f"Unlock {name} before removing it from Btrfs.")
            with mounted_btrfs(owner_device) as mount:
                if sysdev(dev) in members(mount):
                    require(fs_uuid(dev) == fs_uuid(owner_device), "Btrfs UUID mismatch.")
                    state.update(uuid=uuid, removing=True)
                    checkpoint()
                    run("btrfs", "device", "remove", dev, mount)
                else:
                    require(state.get("removing") and not signature(dev),
                            f"{name} is not a member of this Btrfs.")
                require(sysdev(dev) not in members(mount), "Btrfs removal incomplete.")
        state.update(uuid=uuid, detached=True)
        checkpoint()

    if dev.exists():
        check_mapping(dev, device)
        # cryptsetup refuses to close an in-use mapping. Never force or unmount it.
        run("cryptsetup", "close", name)
    if name in volumes:
        require(volumes[name] == (device, uuid), "Volume identity changed.")
        slots = json.loads(output("cryptsetup", "luksDump", "--dump-json-metadata", device))["keyslots"]
        require(state["recovery"] in slots, "Verified recovery keyslot no longer exists.")
        if accepts(d, key):
            run("cryptsetup", "luksRemoveKey", device, key)
            require(not accepts(d, key), f"Key remains active on {name}.")
        del volumes[name]
        save_manifest(store, volumes)
    key.unlink(missing_ok=True)
    sync_dir(store)


def verify(store, volumes, plan, on_demand=False):
    require(not (store / "operation.json").exists(), "Unfinished operation. Resume it first.")
    require(set(volumes) == {d["name"] for d in plan}, "Configuration differs from enrolled volumes.")
    for d in plan:
        verify_key(store, volumes, d)
        dev = mapper(d)
        if dev.exists():
            check_mapping(dev, d["device"])
            if on_demand:
                print(f"{d['name']}: key and mapping verified")
                continue
            owner = pool(plan, d)
            if owner:
                src = pool_device(store, volumes, owner)
                require(signature(dev) == "btrfs" and fs_uuid(dev) == fs_uuid(src),
                        f"Unexpected Btrfs on {dev}.")
            elif d["fsType"]:
                require(signature(dev) == d["fsType"], f"Wrong filesystem on {dev}.")
            print(f"{d['name']}: key and mapping verified")
        else:
            print(f"{d['name']}: key verified, mapping closed")


def change(store, volumes, plan, action, disk):
    entries = select(plan, disk)
    path = entries[0]["diskPath"]
    physical, info = disk_identity(path)
    journal = store / "operation.json"
    pools = {}
    for d in entries:
        owner = pool(plan, d)
        if owner:
            pools[d["name"]] = owner["name"]
    job = dict(action=action, disk=disk, identity=info, entries=entries, pools=pools)
    resuming = journal.exists()
    if resuming:
        state = json.loads(journal.read_text())
        require(state["job"] == job, "Pending operation or disk identity differs. Check configuration.")
    else:
        state = {"job": job, "progress": {}}

    def checkpoint():
        write_file(journal, json.dumps(state, sort_keys=True).encode())

    owners = {}
    for d in entries:
        name = d["name"]
        if action == "--add":
            format_args(d)
        owner = pool(plan, d)
        owners[name] = pool_device(store, volumes, owner) if owner else None
        if not resuming:
            if action == "--add":
                require(name not in volumes and not (store / (name + ".key")).exists(),
                        f"Already managed: {name}")
            else:
                verify_key(store, volumes, d)
        print(f"{d['partition']} -> {name} -> {owners[name] or d['fsType']}")

    new_gpt = action == "--add" and not state.get("partitioned")
    if new_gpt and resuming and list(physical.glob("*/partition")):
        # Interrupt between writing GPT and recording its completion.
        require(len(list(physical.glob("*/partition"))) == len(entries), "Incomplete partition table.")
        for d in entries:
            identify(d)
            blank(d["device"])
        new_gpt = False
    if new_gpt:
        check_empty(path, entries)
    print(f"{disk}: {path} ({physical.name}), {info['size']} bytes, "
          f"serial={info['serial']}, WWN={info['wwn']}")
    if new_gpt:
        print("WARNING: creating GPT and formatting the selected disk will destroy any unrecognized data.")
    elif action == "--add":
        print("Resume initialization using the existing partition table.")
    else:
        print("Retire the disk and revoke its managed keys. Recovery passwords will remain.")
    token = f"{action[2:].upper()} {disk}"
    require(input(f"Type {token} to proceed: ") == token, "Cancelled.")
    require(disk_identity(path) == (physical, info), "Disk changed during confirmation.")
    if new_gpt:
        check_empty(path, entries)
        checkpoint()
        partition_disk(path, entries)
    if action == "--add":
        state["partitioned"] = True
        checkpoint()
    for d in entries:
        require(disk_identity(path) == (physical, info), "Disk identity changed.")
        progress = state["progress"].setdefault(d["name"], {})
        if progress.get("complete"):
            continue
        operation = add if action == "--add" else remove
        operation(store, volumes, d, owners[d["name"]], progress, checkpoint)
        progress["complete"] = True
        checkpoint()
    if action == "--add":
        for d in entries:
            verify_key(store, volumes, d)
    journal.unlink()
    sync_dir(store)
    if action == "--remove":
        print(f"Retired {disk}. Remove its configuration before rebuilding.")
    else:
        print(f"Added {disk}. All new keys verified.")


def validate_plan(stores):
    require(stores and stores[0]["name"] == "disks", "Missing boot key store.")
    names, devices, paths = set(), set(), set()
    for spec in stores:
        name = spec["name"]
        require(re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_.-]*", name) and
                name not in names and name != "hkk-disk-init", f"Invalid store name: {name}")
        names.add(name)
        image, directory = Path(spec["image"]), Path(spec["keyDirectory"])
        for path in (image, Path(str(image) + ".pending"), directory):
            require(path.is_absolute() and path.resolve() == path and path not in paths
                    and not path.is_symlink() and path != Path("/"), f"Unsafe store path: {path}")
            paths.add(path)
        base = image.parent.stat()
        require(stat.S_ISDIR(base.st_mode) and base.st_uid == 0 and not base.st_mode & 0o022,
                f"Unsafe directory: {image.parent}")
        require(spec["devices"], f"Empty key store: {name}")
        for d in spec["devices"]:
            key, device = d["name"], d["device"]
            require(re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", key) and key not in names
                    and key != "hkk-disk-init" and d["keyFile"] == str(directory / (key + ".key")),
                    f"Invalid or duplicate key: {key}")
            require(re.fullmatch(r"/dev/[A-Za-z0-9_./:+-]+", device)
                    and ".." not in Path(device).parts and device not in devices,
                    f"Invalid or duplicate device: {device}")
            names.add(key)
            devices.add(device)


def inspect_stores(stores, policy, attach, initialize):
    """Preflight all volumes. Only missing stores may receive new keys."""
    seen = set()
    todo = []
    for spec in stores:
        name, plan = spec["name"], spec["devices"]
        image, directory = Path(spec["image"]), Path(spec["keyDirectory"])
        pending = Path(str(image) + ".pending")
        if initialize and not image.exists():
            require(not os.path.ismount(directory) and not Path("/dev/mapper", name).exists(),
                    f"Key store already active: {name}")
            volumes = {d["name"]: volume(d) for d in plan}
            todo.append(dict(name=name, image=str(image), volumes=[
                dict(name=key, device=device, uuid=uuid) for key, (device, uuid) in volumes.items()
            ]))
        else:
            if pending.exists():
                require(image.samefile(pending), f"Conflicting pending image: {pending}")
            with key_store(image, directory, policy, attach, False, name) as store:
                volumes = read_manifest(store)
                verify(store, volumes, plan, on_demand=name != "disks")
            # An interruption between linking the final name and unlinking .pending.
            if initialize and pending.exists():
                pending.unlink()
                sync_dir(image.parent)
        for device, uuid in volumes.values():
            require(uuid and uuid not in seen, f"Missing or duplicate LUKS UUID for {device}.")
            seen.add(uuid)
    return todo


def main(plan_path, policy, attach, action, disk=None):
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    stores = json.loads(Path(plan_path).read_text())
    validate_plan(stores)
    if action == "--init":
        # stdout is a machine-readable work list for init.sh.
        with redirect_stdout(sys.stderr):
            todo = inspect_stores(stores, policy, attach, True)
        for spec in todo:
            print(json.dumps(spec))
    elif action == "--verify":
        inspect_stores(stores, policy, attach, False)
    else:
        require(action in ("--add", "--remove") and disk, "Invalid disk operation.")
        require(not any(d["disk"] == disk for spec in stores[1:] for d in spec["devices"]),
                "Refusing whole-disk maintenance on a disk with on-demand keys.")
        boot = stores[0]
        plan = boot["devices"]
        select(plan, disk)
        with key_store(Path(boot["image"]), Path(boot["keyDirectory"]), policy, attach, True) as store:
            change(store, read_manifest(store), plan, action, disk)


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except (OSError, RuntimeError, ValueError, KeyError, EOFError, subprocess.CalledProcessError) as error:
        sys.exit(f"ERROR: {error}")
    except KeyboardInterrupt:
        sys.exit("Interrupted. Repeat the same operation to resume.")
