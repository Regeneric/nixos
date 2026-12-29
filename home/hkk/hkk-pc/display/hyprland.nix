{ config, lib, ... }:

let
  hypr  = config.wayland.windowManager.hyprland;
  left  = "DP-1";
  right = "HDMI-A-2";
in
{
  imports = [ (import ../hyprland { inherit left right; }) ];

  config = lib.mkIf hypr.enable {
    wayland.windowManager.hyprland.settings = {
      config.cursor.default_monitor = left;
      config.render.cm_auto_hdr     = 0;

      monitor = [
        {
          output    = left;
          mode      = "2560x1440@170";
          position  = "0x0";
          scale     = 1;
          transform = 0;
          cm        = "srgb";
          bitdepth  = 8;
          sdr_eotf  = "gamma22";
          vrr       = 2;
        }
        {
          output    = right;
          mode      = "1920x1080@60";
          position  = "2560x192";
          scale     = 0.9375;
          transform = 0;
          cm        = "srgb";
          vrr       = 0;
        }
      ];
    };
  };
}