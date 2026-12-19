# Project only public Disko settings. Never serialize complete LUKS definitions.
{ lib, disks, devices, groups ? {}, keyDirectory ? null }:

let
  # On-demand keys are enrolled on existing partitions only. Never include
  # formatting instructions, shared pools or complete Disko definitions.
  describeKey = d:
    let
      disk = disks.${d.disk};
      part = disk.content.partitions.${d.partition};
    in
    assert lib.assertMsg (d.isLuks && !d.luks.initrdUnlock && part.uuid != null)
      "hkk-disk-init: '${d.id}' must be an existing LUKS partition with initrdUnlock = false and a PARTUUID.";
    {
      inherit (d) disk partition;
      inherit (d.luks) name device;
      diskPath = disk.device;
      gpt = { inherit (part) uuid; number = part._index; };
      keyFile = "${keyDirectory}/${d.luks.name}.key";
    };

  describe = d:
    let
      disk = disks.${d.disk};
      part = disk.content.partitions.${d.partition};
      fs   = d.luks.content;
      btrfs = (fs.type or null) == "btrfs";
      extra = fs.extraArgs or [];
      inGroup = group: member:
        lib.elem member.partition (group.devices.${member.disk} or []);
      peers = lib.filter (other:
        other.id != d.id && (
          lib.elem other.mountDevice extra ||
          lib.any (group: inGroup group d && inGroup group other) (lib.attrValues groups)
        )
      ) devices;
    in
    {
      inherit (d) disk partition name device keyFile allowDiscards fsType subvolumes;
      diskPath = disk.device;
      layout = builtins.attrNames disk.content.partitions;
      gpt = {
        inherit (part) uuid label start end type alignment attributes;
        number = part._index;
      };
      formatArgs = d.luks.extraFormatArgs;
      interactive = d.luks.askPassword;
      fsArgs = extra;
      hasContent = fs != null;
      members = lib.optionals btrfs (map (peer: peer.name) peers);
      # Also recognize other disks that are not managed by autoUnlock.
      shared = btrfs && (peers != [] || lib.any (arg: lib.hasPrefix "/dev/" arg) extra);
    };
in
map (if keyDirectory == null then describe else describeKey) devices
