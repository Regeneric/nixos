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

  disko.devices.disk.xp = {
    type   = "disk";
    device = "/dev/disk/by-id/nvme-XP1000F256G_QDT2014112357";

    content = {
      type = "gpt";

      partitions = {
        firmware = {
          priority = 1;
          uuid     = "7c1c9e0a-0f07-4768-9b71-33dd5c7024b7";
          size     = "2G";
          type     = "0700";

          content = {
            type         = "filesystem";
            format       = "vfat";
            extraArgs    = [ "-F" "32" ];
            mountpoint   = "/boot/firmware";
            mountOptions = [ "umask=0077" ];
          };
        };

        luks = {
          priority = 2;
          uuid = "3fcef54e-d713-4e05-8e47-290c77e64f12";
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
