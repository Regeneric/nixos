{ config, lib, ... }:

{
  wayland.windowManager.hyprland.settings.bind = lib.mkIf config.programs.caelestia.enable [
    {
      # Launcher
      _args = [
        "SUPER + space"
        (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:launcher")'')
      ];
    }
    {
      # Screen brightness up
      _args = [
        "XF86MonBrightnessUp"
        (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:brightnessUp")'')
        { locked = true; }
      ];
    }
    {
      # Screen brightness down
      _args = [
        "XF86MonBrightnessDown"
        (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:brightnessDown")'')
        { locked = true; }
      ];
    }
    {
      # Session menu
      _args = [
        "CTRL + ALT + Delete"
        (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:session")'')
      ];
    }
  ];
}