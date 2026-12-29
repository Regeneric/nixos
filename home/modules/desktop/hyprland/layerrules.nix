{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  wayland.windowManager.hyprland.settings.layer_rule = lib.mkIf hypr.enable [
    {
      match.namespace = "caelestia-(border-exclusion|area-picker|capture-overlay|region-select-overlay)";
      no_anim = true;
    }
    {
      match.namespace = "caelestia-(drawers|background)";
      animation = "fade";
    }
    {
      match.namespace = "hyprpicker|selection|wayfreeze|logout_dialog";
      animation = "fade";
    }
    {
      match.namespace = "launcher";
      animation = "popin 80%";
      blur = true;
    }
  ];
}