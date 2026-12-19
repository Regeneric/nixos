{ ... }:

let
  disko = import ../hkk-pc/disko.nix {};
  inherit (disko.disko.devices.disk.intel.content.partitions) ESP rescue;
  luks = rescue.content;
  
  btrfsOptions = [
    "compress=zstd:3"
    "noatime"
    "discard=async"
  ];
in
{
  boot.initrd.luks.devices.${luks.name} = {
    device = "/dev/disk/by-partuuid/${rescue.uuid}";
    inherit (luks.settings) allowDiscards;
    crypttabExtraOpts = [ "password-cache=no" ];
  };

  fileSystems = {
    "/" = {
      device  = "/dev/mapper/${luks.name}";
      fsType  = "btrfs";
      options = [ "subvol=@root" ] ++ btrfsOptions;
    };

    "/nix" = {
      device  = "/dev/mapper/${luks.name}";
      fsType  = "btrfs";
      options = [ "subvol=@nix" ] ++ btrfsOptions;
    };

    "/var/log" = {
      device  = "/dev/mapper/${luks.name}";
      fsType  = "btrfs";
      options = [ "subvol=@var_log" ] ++ btrfsOptions;
    };

    "/boot" = {
      device  = "/dev/disk/by-partuuid/${ESP.uuid}";
      fsType  = ESP.content.format;
      options = [ "umask=0077" ];
    };
  };

  services.fstrim.enable = true;
}