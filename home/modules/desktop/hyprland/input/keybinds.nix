{ config, lib, osConfig, ... }:

let
  desktop = osConfig.hkk.desktop;
  hypr    = config.wayland.windowManager.hyprland;
in
{
  wayland.windowManager.hyprland.settings.bind = lib.mkIf hypr.enable [
    {
      _args = [
        "SUPER + T"
        (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("${desktop.terminal}")'')
      ];
    }
    {
      _args = [
        "SUPER + F"
        (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("${desktop.fileManager}")'')
      ];
    }
    {
      _args = [
        "SUPER + Q"
        (lib.generators.mkLuaInline "hl.dsp.window.close()")
      ];
    }
    {
      _args = [
        "SUPER + SHIFT + M"
        (lib.generators.mkLuaInline "hl.dsp.exit()")
      ];
    }
  ];
}