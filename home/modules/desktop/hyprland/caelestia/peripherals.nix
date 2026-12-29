{ config, lib, osConfig, ... }:

let
  cfg = config.programs.caelestia;
in
{
  options.programs.caelestia.peripherals.enable =
    lib.mkEnableOption "wireless peripheral battery indicators in Caelestia";

  config = lib.mkIf (cfg.enable && cfg.peripherals.enable) {
    assertions = [
      {
        assertion = osConfig.services.hkk-peripherals.enable or false;
        message = "Caelestia peripherals require services.hkk-peripherals.enable on this host.";
      }
    ];

    programs.caelestia.extraShellPatches = [
      ../../../../../patches/caelestia/peripherals.patch
    ];
  };
}