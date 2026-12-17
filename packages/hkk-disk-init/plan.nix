# Project only public Disko settings. Never serialize complete LUKS definitions.
{ lib, disks, devices, groups ? {} }:

let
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
map describe devices
