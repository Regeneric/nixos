{ config, lib, osConfig, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  wayland.windowManager.hyprland.settings.config.input = lib.mkIf hypr.enable {
    kb_layout = lib.mkDefault osConfig.services.xserver.xkb.layout;
  };
}