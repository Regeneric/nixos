{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia.nightLight;
in
{
  options.programs.caelestia.nightLight = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Show the Night Light quick toggle in Caelestia.";
    };

    temperature = lib.mkOption {
      type        = lib.types.ints.between 1000 6500;
      default     = 4000;
      description = "Night Light colour temperature in Kelvin.";
    };
  };

  config = lib.mkIf (config.programs.caelestia.enable && cfg.enable) {
    programs.caelestia.extraShellPatches = [
      (pkgs.replaceVars ../../../../../patches/caelestia/night-light.patch {
        hyprsunset  = lib.getExe pkgs.hyprsunset;
        temperature = toString cfg.temperature;
      })
    ];
  };
}