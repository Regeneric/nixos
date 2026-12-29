{ config, lib, ... }:

let
  cfg = config.programs.caelestia;
in
{
  options.programs.caelestia.capsLockDot.enable =
    lib.mkEnableOption "a white Caps Lock dot in the Caelestia status bar";

  config = lib.mkIf (cfg.enable && cfg.capsLockDot.enable) {
    programs.caelestia = {
      settings.utilities.toasts.capsLockChanged = false;
      extraShellPatches = [
        ../../../../../patches/caelestia/caps-lock-dot.patch
      ];
    };
  };
}
