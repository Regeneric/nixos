{ config, ... }:

let
  inherit (config.hkk.storage) luks mounts;
in
{
  hkk.storage.luks.autoUnlock = {
    enable = true;
    tpm    = true;

    devices = {
      intel   = [ "work" ];
      adata   = [ "storage1" ];
      sandisk = [ "storage2" ];
    };

    # Explicit flag to forbid auto unlocking
    manualOnly = {
      intel = [ "rescue" ];
    };
  };

  # Prompt for LUKS password if auto unlock isn't possible
  hkk.storage.luks.prompt = {
    enable = true;

    groups = {
      work = {
        devices      = mounts.work.devices;
        priority     = 10;
        unlessExists = luks.containers.disks.image;
      };

      storage = {
        devices      = mounts.storage.devices;
        priority     = 20;
        unlessExists = luks.containers.disks.image;
      };
    };
  };

  # hkk-rescue LUKS container will be opened only for the hkk-rescue update procedure
  hkk.storage.luks.containers.rescue = {
    image      = "/nix/var/secrets/rescue.luks";
    mountpoint = "/nix/var/secrets/rescue";
    onDemand   = true;
  };

  hkk.storage.luks.onDemandKeys.rescue = {
    intel = [ "rescue" ];
  };

  hkk.storage.mounts.storage = {
    devices = {
      adata   = [ "storage1" ];
      sandisk = [ "storage2" ];
    };

    options = [
      "compress=zstd:3"
      "noatime"
      "discard=async"
      "x-systemd.automount"
      "nofail"
      "x-systemd.device-timeout=30s"
    ];

    subvolumes = {
      "/storage" = "@storage";
    };

    permissions = {
      "/storage" = {
        owner = "hkk";
        group = "users";
        mode  = "0770";
      };
    };
  };

  hkk.storage.mounts.work = {
    devices = {
      intel = [ "work" ];
    };

    # Fallback mount for subvolumes if drive isn't available
    fallback = "/fallback";

    options = [
      "compress=zstd:3"
      "noatime"
      "discard=async"
      "nodev"
      "nosuid"
    ];

    subvolumes = {
      "/home/hkk/.cache"          = "@cache_hkk";
      "/tmp"                      = "@tmp";
      "/var/tmp"                  = "@var_tmp";
      "/var/cache"                = "@var_cache";
      "/var/log"                  = "@var_log";
      "/nix/var/nix/builds"       = "@nix_build";
      "/var/lib/systemd/coredump" = "@coredump";
    };

    permissions = {
      "/home/hkk/.cache" = {
        owner = "hkk";
        group = config.users.users.hkk.group;
        mode  = "0700";
      };

      "/tmp" = {
        owner = "root";
        group = "root";
        mode  = "1777";
      };

      "/var/tmp" = {
        owner = "root";
        group = "root";
        mode  = "1777";
      };

      "/var/cache" = {
        owner = "root";
        group = "root";
        mode  = "0755";
      };

      "/var/log" = {
        owner = "root";
        group = "root";
        mode  = "0755";
      };

      "/nix/var/nix/builds" = {
        owner = "root";
        group = "root";
        mode  = "0755";
      };

      "/var/lib/systemd/coredump" = {
        owner = "root";
        group = "root";
        mode  = "0755";
      };
    };
  };

  hkk.storage.mounts.swap = {
    devices = {
      intel = [ "work" ];
    };

    options = [
      "noatime"
      "nodev"
      "nosuid"
      "noexec"
      "nofail"
      "x-systemd.device-timeout=30s"
    ];

    subvolumes = {
      "/swap" = "@swap";
    };

    permissions = {
      "/swap" = {
        owner = "root";
        group = "root";
        mode  = "0700";
      };
    };
  };
}
