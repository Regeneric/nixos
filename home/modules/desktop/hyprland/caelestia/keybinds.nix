{ config, lib, ... }:

let
  directory = "${config.xdg.userDirs.pictures}/Screenshots";
  filename  = "Screenshot_$(date +%Y-%m-%d_%H-%M-%S-%3N).png";
in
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
      # Screenshot
      _args = [
        "Print"
        (lib.generators.mkLuaInline ''hl.dsp.exec_cmd([[caelestia screenshot region --clipboard --save "${directory}/${filename}"]])'')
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
      # Lock screen
      _args = [
        "SUPER + L"
        (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:lock")'')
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