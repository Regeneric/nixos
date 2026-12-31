{ config, lib, osConfig, pkgs, ... }:

let
  cfg = config.programs.caelestia;
  thresholds = cfg.peripherals.batteryWarnings;
in
{
  options.programs.caelestia.peripherals = {
    enable = lib.mkEnableOption "wireless peripheral battery indicators in Caelestia";

    batteryWarnings = lib.mkOption {
      type = lib.types.listOf (lib.types.ints.between 1 100);
      default = [ 20 10 5 ];
      description = "Battery warning thresholds in percent. An empty list disables warnings.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.peripherals.enable) {
    assertions = [
      {
        assertion = osConfig.services.hkk-peripherals.enable or false;
        message = "Caelestia peripherals require services.hkk-peripherals.enable on this host.";
      }
    ];

    programs.caelestia.extraShellPatches = [
      ../../../../../patches/caelestia/peripherals.patch
    ] ++ lib.optional (thresholds != []) (
      pkgs.replaceVars ../../../../../patches/caelestia/battery-warnings.patch {
        thresholds = builtins.toJSON (lib.sort builtins.lessThan (lib.unique thresholds));
        notify = lib.getExe' pkgs.libnotify "notify-send";
      }
    );
  };
}