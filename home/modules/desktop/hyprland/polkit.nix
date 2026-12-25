{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  services.hyprpolkitagent.enable = lib.mkDefault hypr.enable;
}