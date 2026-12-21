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

  mountedAt = path: p: (p.content.mountpoint or null) == path;
  # Prefer the existing EFI layout even if another disk has a firmware partition.
  firmwarePath = "/boot/firmware";
  pi = !(lib.any (mountedAt efiMountPoint) partitions)
    && lib.any (mountedAt firmwarePath) partitions;
  bootPath = if pi then firmwarePath else efiMountPoint;
  kind = if pi then "Raspberry Pi firmware" else "EFI";
  boot = one "${kind} partition mounted at ${bootPath}" (mountedAt bootPath) partitions;
  types = if pi then [ "0700" "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7" ]
    else [ "ef00" "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" ];
in
assert lib.assertMsg (!pi || !secureBootLuks) "hkk-restore (${host}): Pi firmware cannot use Lanzaboote keys";
assert lib.assertMsg (
  lib.elem (lib.toLower boot.type) types
  && boot.content.type == "filesystem" && boot.content.format == "vfat"
) "hkk-restore (${host}): expected a VFAT ${kind} partition at ${bootPath}";
{
  schemaVersion = if pi then 2 else 1;
  inherit host;

  root = {
    partuuid = rootID;
    inherit (root) encrypted;
    mapper = if root.encrypted then root.part.content.name else null;
    filesystem = "btrfs";
  };

  ${if pi then "firmware" else "efi"} = {
    partuuid = uniqueID bootPath boot;
    filesystem = boot.content.format;
    mountpoint = bootPath;
  } // lib.optionalAttrs pi { loader = "raspberrypi-kernel"; };

  subvolumes = {
    root          = root.name;
    home          = subvolume "/home";
    nix           = subvolume "/nix";
    snapshots     = subvolume "/.snapshots";
    homeSnapshots = subvolume "/home/.snapshots";
  };
} // lib.optionalAttrs secureBootLuks { inherit secureBootLuks; }
