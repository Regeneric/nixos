{ config, lib, ... }:

let
  cfg = config.hardware.battery.chargeThresholds;
in
{
  options.hardware.battery.chargeThresholds = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Enable battery charge threshold.";  
    };

    start = lib.mkOption {
      type        = lib.types.ints.between 0 99;
      default     = 75;
      description = "Battery percentage below which charging starts.";
    };

    stop = lib.mkOption {
      type        = lib.types.ints.between 1 100;
      default     = 80;
      description = "Battery charge start threshold must be lower than stop threshold."; 
    };
  };

  config = {
    assertions = [
      {
        assertion = !cfg.enable || cfg.start < cfg.stop;
        message   = "Battery charge start threshold must be lower than stop thershold.";
      }
    ];

    powerManagement.enable = lib.mkDefault true;

    services.power-profiles-daemon.enable = lib.mkDefault true;
    services.upower = {
      enable                 = lib.mkDefault true;
      usePercentageForPolicy = lib.mkDefault true;
      percentageLow          = lib.mkDefault 20;
      percentageCritical     = lib.mkDefault 10;
      percentageAction       = lib.mkDefault 5;
      criticalPowerAction    = lib.mkDefault (if config.swapFile.enable then "Hibernate" else "PowerOff");
    };


    services.udev.extraRules = lib.mkIf cfg.enable ''
      ACTION=="add", SUBSYSTEM=="power_supply", KERNEL=="BAT[0-9]*", TEST=="charge_control_start_threshold", TEST=="charge_control_end_threshold", ATTR{charge_control_start_threshold}="${toString cfg.start}", ATTR{charge_control_end_threshold}="${toString cfg.stop}"
    '';
  };
}
