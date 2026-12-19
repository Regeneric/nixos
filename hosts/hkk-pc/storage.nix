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
    ];

    subvolumes = {
      "/storage" = "@storage"; 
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
      "/var/tmp/nix-build"        = "@nix_build";
      "/var/lib/systemd/coredump" = "@coredump";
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
    ];
    
    subvolumes = {
      "/swap" = "@swap";
    };
  };
}
