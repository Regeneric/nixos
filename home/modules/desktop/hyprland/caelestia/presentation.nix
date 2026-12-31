{ config, lib, ... }:

let
  cfg = config.programs.caelestia;
  key = "SUPER + SHIFT + P";
in
{
  options.programs.caelestia.presentation.enable =
    lib.mkEnableOption "presentation mode in Caelestia" // { default = true; };

  config = lib.mkIf (cfg.enable && cfg.presentation.enable) {
    programs.caelestia.extraShellPatches = lib.mkOrder 1600 [
      ../../../../../patches/caelestia/presentation.patch
      ../../../../../patches/caelestia/quick-toggles.patch
    ];

    hkk.hyprland.shortcutLabels.${key} = {
      group = "Caelestia";
      label = "Toggle presentation mode";
    };

    wayland.windowManager.hyprland.settings.bind = [
      {
        _args = [
          key
          (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:togglePresentation")'')
        ];
      }
    ];
  };
}