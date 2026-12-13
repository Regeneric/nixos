{ config, lib, ... }:

{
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
}
