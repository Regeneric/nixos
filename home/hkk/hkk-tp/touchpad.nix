{ config, lib, ... }:

{
  # Match the libinput settings in home/modules/desktop/plasma/touchpad.nix.
  wayland.windowManager.hyprland.settings.device = lib.mkIf config.wayland.windowManager.hyprland.enable [
    {
      name                    = "syna8022:00-06cb:ce67-touchpad";
      enabled                 = true;
      accel_profile           = "flat";
      sensitivity             = 0.0;
      scroll_method           = "2fg";
      scroll_factor           = 1.0;
      natural_scroll          = true;
      left_handed             = false;
      middle_button_emulation = false;
      clickfinger_behavior    = true;
      tap_to_click            = true;
      tap_button_map          = "lrm";
      tap_and_drag            = true;
      drag_lock               = 0;
      disable_while_typing    = true;
    }
  ];

  programs.plasma.input.laptop = {
    enable = true;

    touchpad = {
      name      = "SYNA8022:00 06CB:CE67 Touchpad";
      vendorId  = "06cb";
      productId = "ce67";
    };

    trackpoint = {
      name      = "TPPS/2 Elan TrackPoint";
      vendorId  = "0002";
      productId = "000a";
    };
  };
}
