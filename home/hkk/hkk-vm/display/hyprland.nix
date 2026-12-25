{ config, lib, ... }:

{
  wayland.windowManager.hyprland.settings.monitor = lib.mkIf config.wayland.windowManager.hyprland.enable [
    {
      output   = "Virtual-1";
      mode     = "1920x1200@59.88";
      position = "0x0";
      scale    = 1.066667;
    }
  ];
}