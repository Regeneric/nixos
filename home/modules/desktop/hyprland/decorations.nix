{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  wayland.windowManager.hyprland.settings.config.decoration = lib.mkIf hypr.enable {
    rounding       = lib.mkDefault 15;
    rounding_power = lib.mkDefault 2;

    shadow = {
      enabled      = lib.mkDefault true;
      range        = lib.mkDefault 15;
      render_power = lib.mkDefault 4;
    };

    blur = {
      enabled           = lib.mkDefault true;
      size              = lib.mkDefault 8;
      passes            = lib.mkDefault 2;
      xray              = lib.mkDefault false;
      special           = lib.mkDefault false;
      ignore_opacity    = lib.mkDefault true;
      new_optimizations = lib.mkDefault true;
      popups            = lib.mkDefault true;
      input_methods     = lib.mkDefault true;
    };
  };
}