{ lib, ... }:

{
  gamescope = {
    enable    = lib.mkDefault false;
    extraArgs = lib.mkDefault [];

    settings = {
      nested-width             = lib.mkDefault 2560;
      nested-height            = lib.mkDefault 1440;
      output-width             = lib.mkDefault 2560;
      output-height            = lib.mkDefault 1440;
      nested-refresh           = lib.mkDefault null;
      nested-unfocused-refresh = lib.mkDefault 30;

      fullscreen               = lib.mkDefault true;
      borderless               = lib.mkDefault false;
      filter                   = lib.mkDefault "linear";
      scaler                   = lib.mkDefault "auto";
      sharpness                = lib.mkDefault null;
      adaptive-sync            = lib.mkDefault false;
      hdr-enabled              = lib.mkDefault false;
      grab                     = lib.mkDefault false;
      force-grab-cursor        = lib.mkDefault false;
      expose-wayland           = lib.mkDefault false;
    };
  };
}