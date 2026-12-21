{ config, lib, ... }:

let 
  inherit (lib) types;
  inherit (config.users) users groups;
  
  disks = lib.filterAttrs (_: d: d.enable) config.hkk.storage.ramdisks;

  diskType = types.submodule ({ config, ... }: {
    options = {
      enable     = lib.mkEnableOption "RAM disk";
      enableSwap = lib.mkEnableOption "Allow moving data from RAM disk to swap";
      
      size = lib.mkOption {
        type        = types.strMatching "([1-9][0-9]*[KkMmGg]|([1-9][0-9]?|100)%)";
        default     = "25%";
        example     = "8G";
        description = "Upper limit for tmpfs data, as a size or a percentage of physical RAM.";
      };

      owner = lib.mkOption {
        type        = types.nonEmptyStr;
        default     = "root";
        description = "Local user who owns the mount root.";
      };

      group = lib.mkOption {
        type        = types.nonEmptyStr;
        default     = users.${config.owner}.group or "root";
        defaultText = "Primary group of the owner";
        description = "Local group that owns the mount root.";
      };

      mode = lib.mkOption {
        type        = types.strMatching "[0-7]{4}";
        default     = "0700";
        description = "Permissions bits of the mount root in octal."; 
      };
    };
  });

  validPath = path:
    lib.hasPrefix "/" path && lib.all (part:
      builtins.match "[a-zA-Z0-9_.+-]+" part != null && !lib.elem part [ "." ".." ]
    ) (lib.tail (lib.splitString "/" path));
in
{
  options.hkk.storage.ramdisks = lib.mkOption {
    type    = types.attrsOf diskType;
    default = {};
    example = { "/ramdisk" = { owner = "hkk"; size = "8G"; }; };
    description = "Volatile tmpfs filesystems keyed by absolute mount path."; 
  };

  config = lib.mkIf (disks != {}) {
    assertions = lib.concatLists (lib.mapAttrsToList (path: d: [
      {
        assertion = validPath path;
        message   = "RAM disk: invalid mount path '${path}'.";
      }
      {
        assertion = !lib.any (m: m.where == path) config.systemd.mounts;
        message   = "RAM disk '${path}' conflicts with an existing systemd mount.";
      }
      {
        assertion = users ? ${d.owner} && groups ? ${d.group};
        meesage   = "RAM disk '${path}': unknown owner or group '${d.owner}:${d.group}'";
      }
    ]) disks);

    fileSystems = lib.mapAttrs (_: d: {
      device = "tmpfs";
      fsType = "tmpfs";

      options = [
        "size=${d.size}"
        "uid=${d.owner}"
        "gid=${d.group}"
        "mode=${d.mode}"
        "nodev"
        "nosuid"
      ] ++ lib.optional (!d.enableSwap) "noswap";
    }) disks;

    systemd.tmpfiles.settings."10-hkk-ramdisks" = lib.mapAttrs (_: d: {
      z = {
        user = d.owner;
        inherit (d) group mode;
      };
    }) disks;
  };
}