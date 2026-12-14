{ lib, ... }:

let 
  btrfsOptions = [
    "compress=zstd:3"
    "noatime"
    "discard=async"
  ];

  tmpOptions = btrfsOptions ++ [
    "nodev"
    "nosuid"
  ];
in
{
  services.fstrim.enable = lib.mkDefault true;

  systemd.tmpfiles.rules = [
    "z /home/hkk/.cache 0700 hkk users -"
  ];

  disko.devices.disk.main = {
    type = "disk";

    content = {
      type = "gpt";

      partitions = {
        ESP = {
          priority = 1;
          size = lib.mkDefault "2G";
          type = "EF00";

          content = {
            type = "filesystem";
            format = "vfat";
            extraArgs = [ "-F" "32" ];
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };

        luks = {
          size = lib.mkDefault "100%";
          type = "8300";

          content = {
            type = "luks";
            name = lib.mkDefault "cryptroot";
            askPassword = lib.mkDefault true;

            settings = {
              allowDiscards = lib.mkDefault true;
            };

            extraFormatArgs = [
              "--type" "luks2"
              "--cipher" "aes-xts-plain64"
              "--key-size" "512"
              "--sector-size" "4096"
              "--pbkdf" "argon2id"
            ];

            content = {
              type = "btrfs";
              
              # Subvolumes are designed to be Snapper compatible
              subvolumes = {
                "/@root" = {
                  mountpoint   = "/";
                  mountOptions = lib.mkDefault btrfsOptions;
                };

                "/@home" = {
                  mountpoint   = "/home";
                  mountOptions = lib.mkDefault btrfsOptions;
                };

                "/@nix" = {
                  mountpoint   = "/nix";
                  mountOptions = lib.mkDefault btrfsOptions;
                };

                "/@var_log" = {
                  mountpoint   = "/var/log";
                  mountOptions = lib.mkDefault btrfsOptions;
                };

                "/@tmp" = {
                  mountpoint   = "/tmp";
                  mountOptions = lib.mkDefault tmpOptions;
                };

                "/@var_tmp" = {
                  mountpoint   = "/var/tmp";
                  mountOptions = lib.mkDefault tmpOptions;
                };

                "/@cache_hkk" = {
                  mountpoint   = "/home/hkk/.cache";
                  mountOptions = lib.mkDefault tmpOptions;
                };

                "/@snapshots" = {
                  mountpoint   = "/.snapshots";
                  mountOptions = lib.mkDefault btrfsOptions;
                };

                "/@home_snapshots" = {
                  mountpoint   = "/home/.snapshots";
                  mountOptions = lib.mkDefault btrfsOptions;
                };

                "/@swap" = {
                  mountpoint   = "/swap";    # Onlu for SWAP file; default SWAP mechanism is Zram
                  mountOptions = lib.mkDefault [ "noatime" "nodev" "nosuid" "noexec" ];
                };
              };
            };
          };
        };
      };
    };
  };
}
