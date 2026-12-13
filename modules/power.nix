{ lib, ... }:

{
  powerManagement.enable = lib.mkDefault true;

  services.power-profiles-daemon.enable = lib.mkDefault true;
  services.upower = {
    enable                 = lib.mkDefault true;
    usePercentageForPolicy = lib.mkDefault true;
    percentageLow          = lib.mkDefault 20;
    percentageCritical     = lib.mkDefault 5;
    percentageAction       = lib.mkDefault 2;
    criticalPowerAction    = lib.mkDefault "PowerOff";
  };
}
