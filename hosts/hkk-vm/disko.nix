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
  
  disko.devices.disk.virtual = {
    type   = "disk";
    device = "/dev/vda";

    content = {
      type = "gpt";

      partitions = {
        ESP = {
          priority = 1;
          uuid     = "5d0833ca-c222-4851-9e52-e11264375c1a";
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
          uuid = "06f80ee2-42b3-4ba1-8a95-c8b0b0048ed3";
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
