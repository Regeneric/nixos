{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  wayland.windowManager.hyprland.settings.device = lib.mkIf hypr.enable (
    map (name: {
      inherit name;
      accel_profile           = "flat";
      sensitivity             = 0.0;
      scroll_factor           = 1.0;
      natural_scroll          = false;
      left_handed             = false;
      middle_button_emulation = false;
    }) [
      "logitech-pro-x-2-1"
      "m600-5.4-mouse"
    ]
  );
}
