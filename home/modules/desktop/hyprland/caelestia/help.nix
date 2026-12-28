{ config, lib, ... }:

let
  key = "SUPER + F1";
in
{
  config = lib.mkIf config.programs.caelestia.enable {
    programs.caelestia.extraShellPatches = [
      ../../../../../patches/caelestia/shortcuts-help.patch
    ];

    hkk.hyprland.shortcutLabels.${key} = {
      group = "Help";
      label = "Keyboard shortcuts";
    };

    wayland.windowManager.hyprland.settings.bind = [
      {
        _args = [
          key
          (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:shortcutHelp")'')
        ];
      }
    ];
  };
}