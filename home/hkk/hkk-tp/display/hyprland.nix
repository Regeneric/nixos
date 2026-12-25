{ config, lib, ... }:

{
  wayland.windowManager.hyprland.settings.monitor = lib.mkIf config.wayland.windowManager.hyprland.enable [
    {
      output    = "eDP-1";
      mode      = "1920x1200@60";
      position  = "0x0";
      scale     = 1.066667;
      transform = 0;
      cm        = "srgb";
      vrr       = 0;
    }
  ];
}