{ ... }:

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
  services.fstrim.enable = true;

  fileSystems."/home/hkk/.cache".options = [
    "X-mount.owner=hkk"
    "X-mount.group=users"
    "X-mount.mode=0700"
  ];

  disko.devices.disk.wd = {
    type   = "disk";
    device = "/dev/disk/by-id/nvme-WD_PC_SN740_SDDQNQD-512G-1201_23306S809008";

    content = {
      type = "gpt";

      partitions = {
        ESP = {
          priority = 1;
          uuid     = "16bd2164-67a8-4473-b9bb-5fecffb49aa1";
          size     = "2G";
          type     = "EF00";

          content = {
            type         = "filesystem";
            format       = "vfat";
            extraArgs    = [ "-F" "32" ];
            mountpoint   = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };

        luks = {
          uuid = "0152bce2-0be1-41d8-9657-8cb1675b58dd";
          size = "100%";
          type = "8309";

          content = {
            type        = "luks";
            name        = "cryptroot";
            askPassword = true;

            settings = {
              allowDiscards = true;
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
                  mountOptions = btrfsOptions;
                };

                "/@home" = {
                  mountpoint   = "/home";
                  mountOptions = btrfsOptions;
                };

                "/@nix" = {
                  mountpoint   = "/nix";
                  mountOptions = btrfsOptions;
                };

                "/@var_log" = {
                  mountpoint   = "/var/log";
                  mountOptions = btrfsOptions;
                };

                "/@tmp" = {
                  mountpoint   = "/tmp";
                  mountOptions = tmpOptions;
                };

                "/@var_tmp" = {
                  mountpoint   = "/var/tmp";
                  mountOptions = tmpOptions;
                };

                "/@cache_hkk" = {
                  mountpoint   = "/home/hkk/.cache";
                  mountOptions = tmpOptions;
                };

                "/@snapshots" = {
                  mountpoint   = "/.snapshots";
                  mountOptions = btrfsOptions;
                };

                "/@home_snapshots" = {
                  mountpoint   = "/home/.snapshots";
                  mountOptions = btrfsOptions;
                };

                "/@containers" = {
                  mountpoint   = "/var/lib/nixos-containers";
                  mountOptions = btrfsOptions;
                };

                "/@containers_snapshots" = {
                  mountpoint   = "/var/lib/nixos-containers/.snapshots";
                  mountOptions = btrfsOptions;
                };

                # Dedicated subvolume for optional disk swap
                "/@swap" = {
                  mountpoint   = "/swap";
                  mountOptions = [ "noatime" "nodev" "nosuid" "noexec" ];
                };
              };
            };
          };
        };
      };
    };
  };
}
