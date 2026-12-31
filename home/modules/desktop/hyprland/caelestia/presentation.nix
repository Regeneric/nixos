{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;
  presentation = cfg.presentation;
  key = "SUPER + SHIFT + P";
in
{
  options.programs.caelestia.presentation = {
    enable = lib.mkEnableOption "presentation mode in Caelestia" // { default = true; };
    automatic = lib.mkEnableOption "presentation mode during screen capture";
    ignore.screen = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "hkk-replay" ];
      description = "Screen capture applications excluded from automatic presentation mode.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.presentation.enable) {
    programs.caelestia.extraShellPatches = lib.mkOrder 1600 [
      (pkgs.replaceVars ../../../../../patches/caelestia/presentation.patch {
        autoPresentation = if presentation.automatic
          then "Privacy.sharing(${builtins.toJSON (map lib.toLower presentation.ignore.screen)})"
          else "false";
      })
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