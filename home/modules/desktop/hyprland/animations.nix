{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  wayland.windowManager.hyprland.settings.animation = lib.mkIf hypr.enable [
    {
      leaf    = "fadeSwitch";
      enabled = false;
    }
  ];
}