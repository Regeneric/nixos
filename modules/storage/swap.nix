{ config, lib, pkgs, ... }:

let
  cfg      = config.swapFile;
  hasMount = config.fileSystems ? "/swap";
  optional = lib.elem "nofail" (config.fileSystems."/swap".options or []);
in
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
    assertions = [
      {
        assertion = cfg.enable -> hasMount;
        message   = "swapFile.enable requires a dedicated /swap mount.";
      }
    ];

    zramSwap = {
      enable        = lib.mkDefault true;
      algorithm     = lib.mkDefault "zstd";
      memoryPercent = lib.mkDefault 50;
      priority      = lib.mkDefault 100;
    };

    swapDevices = lib.mkIf cfg.enable [
      {
        device   = "/swap/swapfile";
        size     = cfg.size;
        priority = 10;
        options  = lib.optional optional "nofail";
      }
    ];

    systemd.services.mkswap-swap-swapfile = lib.mkIf cfg.enable {
      restartIfChanged = lib.mkForce true;
      stopIfChanged    = false;
      requiredBy       = [ "swap-swapfile.swap" ];

      serviceConfig.RemainAfterExit        = lib.mkForce true;
      unitConfig.ConditionPathIsMountPoint = "/swap";
    };

    systemd.services.hkk-swap-cleanup = lib.mkIf (!cfg.enable && hasMount) {
      wantedBy  = [ "multi-user.target" ];
      wants     = [ "swap.mount" ];
      conflicts = [ "swap-swapfile.swap" ];
      after     = [ "swap.mount" "swap-swapfile.swap" ];

      unitConfig = {
        ConditionPathIsMountPoint   = "/swap";
        ConditionPathExists         = "/swap/swapfile";
        ConditionPathIsSymbolicLink = "!/swap/swapfile";
      };

      serviceConfig = {
        Type          = "oneshot";
        ExecCondition = "${pkgs.util-linux}/bin/blkid -p -n swap /swap/swapfile";
        ExecStart     = "${pkgs.coreutils}/bin/rm -- /swap/swapfile";
      };
    };

    boot.kernel.sysctl."vm.swappiness" = lib.mkDefault 60;
  };
}
