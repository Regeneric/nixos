# Project only public recovery data. Full Disko/LUKS definitions can contain secrets.
{ lib, host, disks, efiMountPoint, secureBootLuks ? false }:

let
  fail = message: throw "hkk-restore (${host}): ${message}";
  one = label: predicate: lib.findSingle predicate
    (fail "missing ${label}") (fail "ambiguous ${label}");

  partitions = lib.concatMap (disk:
    lib.optionals ((disk.content.type or null) == "gpt")
      (lib.attrValues disk.content.partitions)
  ) (lib.attrValues disks);

  partuuid = part:
    if part.uuid == null then null else lib.toLower part.uuid;

  uniqueID = label: part:
    let id = partuuid part;
    in
    if id == null then fail "${label} requires an explicit GPT PARTUUID"
    else if lib.count (p: partuuid p == id) partitions != 1
    then fail "duplicate PARTUUID ${id} for ${label}"
    else id;

  # A rescue partition can have identically named, unmounted subvolumes.
  volumes = lib.concatMap (part:
    let
      encrypted = (part.content.type or null) == "luks";
      fs = if encrypted then part.content.content else part.content;
    in
    lib.optionals ((fs.type or null) == "btrfs") (
      map (subvol: {
        inherit part encrypted;
        inherit (subvol) mountpoint;
        name = lib.removePrefix "/" subvol.name;
      }) (lib.attrValues fs.subvolumes)
    )
  ) partitions;

  volumeAt = path: one "Btrfs subvolume mounted at ${path}"
    (v: v.mountpoint == path) volumes;
  root = volumeAt "/";
  rootID = uniqueID "/" root.part;

  subvolume = path:
    let volume = volumeAt path;
    in
    if partuuid volume.part != rootID
    then fail "${path} must belong to the same Btrfs as /"
    else volume.name;

  esp = one "EFI partition mounted at ${efiMountPoint}"
    (p: (p.content.mountpoint or null) == efiMountPoint) partitions;
in
assert lib.assertMsg (
  lib.elem (lib.toLower esp.type) [ "ef00" "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" ]
  && esp.content.type == "filesystem" && esp.content.format == "vfat"
) "hkk-restore (${host}): ${efiMountPoint} must be a VFAT EFI System Partition";
{
  schemaVersion = 1;
  inherit host;

  root = {
    partuuid = rootID;
    inherit (root) encrypted;
    mapper = if root.encrypted then root.part.content.name else null;
    filesystem = "btrfs";
  };

  efi = {
    partuuid = uniqueID efiMountPoint esp;
    filesystem = esp.content.format;
    mountpoint = efiMountPoint;
  };

  subvolumes = {
    root          = root.name;
    home          = subvolume "/home";
    nix           = subvolume "/nix";
    snapshots     = subvolume "/.snapshots";
    homeSnapshots = subvolume "/home/.snapshots";
  };
} // lib.optionalAttrs secureBootLuks { inherit secureBootLuks; }
