{ config, lib, osConfig, ... }:

let
  cfg    = config.programs.plasma.powerdevil;
  upower = osConfig.services.upower;

  common = {
    powerButtonAction   = lib.mkDefault "showLogoutScreen";
    whenLaptopLidClosed = lib.mkDefault "sleep";
    autoSuspend.action  = lib.mkDefault "sleep";
  };
in
{
  options.programs.plasma.powerdevil = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = false;
      description = "Apply shared PowerDevil settings.";
    };

    fullCharge.enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Show the 'Charge to 100%' checkbox.";
    };
  };

  config = lib.mkIf (config.programs.plasma.enable && cfg.enable) {
    xdg.configFile."hkk/charge-full" = lib.mkIf cfg.fullCharge.enable {
      text = "enabled\n";
    };

    programs.plasma.powerdevil = {
      general.pausePlayersOnSuspend = lib.mkDefault true;

      batteryLevels = {
        lowLevel       = lib.mkDefault upower.percentageLow;
        criticalLevel  = lib.mkDefault upower.percentageCritical;
        criticalAction = lib.mkDefault "nothing";
      };

      AC = lib.recursiveUpdate common {
        powerProfile               = lib.mkDefault "performance";
        dimDisplay.enable          = lib.mkDefault false;
        turnOffDisplay.idleTimeout = lib.mkDefault "never";
        autoSuspend.idleTimeout    = lib.mkDefault (180 * 60);

        inhibitLidActionWhenExternalMonitorConnected = lib.mkDefault true; 
      };

      battery = lib.recursiveUpdate common {
        powerProfile               = lib.mkDefault "balanced";
        dimDisplay.enable          = lib.mkDefault true;
        dimDisplay.idleTimeout     = lib.mkDefault (15 * 60);
        turnOffDisplay.idleTimeout = lib.mkDefault (60 * 60);
        autoSuspend.idleTimeout    = lib.mkDefault (90 * 60);

        inhibitLidActionWhenExternalMonitorConnected = lib.mkDefault true;
      };

      lowBattery = lib.recursiveUpdate common {
        powerProfile               = lib.mkDefault "powerSaving";
        displayBrightness          = lib.mkDefault 25;
        keyboardBrightness         = lib.mkDefault 0;
        dimDisplay.enable          = lib.mkDefault true;
        dimDisplay.idleTimeout     = lib.mkDefault (5 * 60);
        turnOffDisplay.idleTimeout = lib.mkDefault (10 * 60);
        autoSuspend.idleTimeout    = lib.mkDefault (15 * 60);

        inhibitLidActionWhenExternalMonitorConnected = lib.mkDefault false;
      };
    };
  };
}
