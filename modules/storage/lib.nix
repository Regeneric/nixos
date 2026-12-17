{ config, lib }:

let
  disks = config.disko.devices.disk or {};

  resolvePartition = disk: partition:
    let
      table   = disks.${disk}.content.partitions or {};
      part    = table.${partition} or null;
      content = part.content or null;
      isLuks  = (content.type or null) == "luks";
      fs      = if isLuks then content.content or null else content;
    in
    {
      inherit disk partition isLuks;

      id              = "${disk}.${partition}";
      diskExists      = builtins.hasAttr disk disks;
      partitionExists = part != null;
      luks            = if isLuks then content else null;

      mountDevice =
        if isLuks then "/dev/mapper/${content.name}"
        else part.device or null;

      fsType =
        if (fs.type or null) == "btrfs" then "btrfs"
        else if (fs.type or null) == "filesystem" then fs.format
        else null;

      subvolumes = map
        (subvol: lib.removePrefix "/" subvol.name)
        (lib.attrValues (fs.subvolumes or {}));
    };
in
{
  resolveDevices = entries: lib.concatLists (
    lib.mapAttrsToList (disk: map (resolvePartition disk)) entries
  );
}
