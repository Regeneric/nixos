{ ... }:

let
  btrfsOptions = [
    "compress=zstd:3"
    "noatime"
    "discard=async"
  ];
in
{
  services.fstrim.enable = true;

  systemd.tmpfiles.rules = [
    "z /home/hkk/.cache 0700 hkk users -"
  ];

  disko.devices.disk.crucial = {
    type   = "disk";
    device = "/dev/disk/by-id/nvme-CT500P5PSSD8_214833148FFE";

    content = {
      type = "gpt";

      partitions = {
        ESP = {
          priority = 1;
          uuid     = "f9c3783c-bcc5-41ec-9b51-c763ad6cb96b";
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

        root = {
          uuid = "7dcca492-d80a-4c43-8a22-75bb4db99fee";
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

                # Dedicated subvolume for fallback system mounts
                "/@fallback" = {
                  mountpoint   = "/fallback";
                  mountOptions = btrfsOptions;
                };
              };
            };
          };
        };
      };
    };
  };

  disko.devices.disk.intel = {
    type   = "disk";
    device = "/dev/disk/by-id/nvme-eui.0000000001000000e4d25c4fe5e04d01";

    content = {
      type = "gpt";

      partitions = {
        ESP = {
          priority = 1;
          uuid     = "314e2eb6-1891-437d-80a1-f57c66a16199";
          size     = "2G";
          type     = "EF00";

          content = {
            type         = "filesystem";
            format       = "vfat";
            extraArgs    = [ "-F" "32" ];
          };
        };

        rescue = {
          uuid = "ecf4ec23-18f3-45aa-901c-2aae52f633fc";
          size = "24G";
          type = "8309";

          content = {
            type         = "luks";
            name         = "cryptrescue";
            askPassword  = true;
            initrdUnlock = false;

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

              # Mounted exclusively by hkk-rescue
              subvolumes = {
                "/@root"    = {};
                "/@nix"     = {};
                "/@var_log" = {};
              };
            };
          };
        };

        work = {
          uuid = "be37d8f3-f241-4d63-95d6-5d15d201660b";
          size = "100%";
          type = "8309";

          content = {
            type         = "luks";
            name         = "cryptwork";
            askPassword  = true;
            initrdUnlock = false;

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

              # Mounted dynamically with fallback to the system disk
              subvolumes = {
                "/@cache_hkk" = {};
                "/@tmp"       = {};
                "/@var_tmp"   = {};
                "/@var_cache" = {};
                "/@var_log"   = {};
                "/@nix_build" = {};
                "/@coredump"  = {};
                "/@swap"      = {};
              };
            };
          };
        };
      };
    };
  };

  disko.devices.disk.adata = {
    type   = "disk";
    device = "/dev/disk/by-id/ata-ADATA_SU900_2J0820068091";

    content = {
      type = "gpt";

      partitions = {
        storage1 = {
          uuid = "b52e9151-ecec-465c-9e8f-d8e69f691a12";
          size = "100%";
          type = "8309";

          content = {
            type         = "luks";
            name         = "cryptstorage1";
            askPassword  = true;
            initrdUnlock = false;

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
          };
        };
      };
    };
  };

  disko.devices.disk.sandisk = {
    type   = "disk";
    device = "/dev/disk/by-id/ata-SanDisk_SDSSDH3_1T00_21371K448915";

    content = {
      type = "gpt";

      partitions = {
        storage2 = {
          uuid = "0eefba5f-52f9-44b9-98a8-39f2d52198fc";
          size = "100%";
          type = "8309";

          content = {
            type         = "luks";
            name         = "cryptstorage2";
            askPassword  = true;
            initrdUnlock = false;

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

            # Disko processes independent disks in alphabetical order.
            # ADATA must be unlocked before SanDisk creates the shared Btrfs.
            content = {
              type = "btrfs";

              extraArgs = [
                "--label" "storage"
                "--data" "single"
                "--metadata" "raid1"
                "/dev/mapper/cryptstorage1"
              ];

              subvolumes = {
                "/@storage" = {};
              };
            };
          };
        };
      };
    };
  };
}
