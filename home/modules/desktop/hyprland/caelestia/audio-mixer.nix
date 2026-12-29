{ config, lib, pkgs, ... }:

let
  key = "CTRL + ALT + V";
in
{
  config = lib.mkIf config.programs.caelestia.enable {
    home.packages = [ pkgs.pwvucontrol ];

    programs.caelestia.settings.services.audioIncrement = lib.mkDefault 0.05;

    programs.caelestia.extraShellPatches = [
      ../../../../../patches/caelestia/audio-mixer.patch
    ];

    hkk.hyprland.shortcutLabels.${key} = {
      group = "Multimedia";
      label = "Open PipeWire volume control";
    };

    wayland.windowManager.hyprland.settings.bind = [
      {
        _args = [
          key
          (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("${lib.getExe' pkgs.pwvucontrol "pwvucontrol"}")'')
        ];
      }
    ];
  };
}