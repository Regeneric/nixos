{ config, lib, ... }:

{
  options.swapFile = {
    enable = lib.mkEnableOption "Disk swap file";

    size = lib.mkOption {
      type        = lib.types.ints.positive;
      default     = 32 * 1024;
      description = "SWAP file size in MiB";
    };
  };

  config = {
    zramSwap = {
      enable        = lib.mkDefault true;
      algorithm     = lib.mkDefault "zstd";
      memoryPercent = lib.mkDefault 50;
      priority      = lib.mkDefault 100;
    };

    swapDevices = lib.mkIf config.swapFile.enable [
      {
        device   = lib.mkDefault "/swap/swapfile";      # Active swapfile on Btrfs subvolume prevents snapshots; hence the custom path
        size     = config.swapFile.size;
        priority = lib.mkDefault 10; 
      }
    ];

    systemd.tmpfiles.rules = lib.mkIf (!config.swapFile.enable) [
      "r /swap/swapfile - - - -"
    ];

    boot.kernel.sysctl."vm.swappiness" = lib.mkDefault 60;
  };
}
