{ config, lib, ... }:

{
  programs.plasma.display.outputs = lib.mkIf config.programs.plasma.enable {
    "DP-1" = {
      mode               = "2560x1440@170";
      position           = "0,0";
      priority           = "1";
      scale              = "1.0";
      rotation           = "none";
      colorProfileSource = "sRGB";
      maxbpc             = "automatic";
      colorPowerTradeoff = "preferAccuracy";
      vrrpolicy          = "automatic";
      hdr                = "disable";
      wcg                = "enable";
    };

    "HDMI-A-2" = {
      mode               = "1920x1080@60";
      position           = "2560,192";
      priority           = "2";
      scale              = "0.941667";
      rotation           = "none";
      colorProfileSource = "sRGB";
      maxbpc             = "automatic";
      colorPowerTradeoff = "preferAccuracy";
      vrrpolicy          = "never";
      hdr                = "disable";
      wcg                = "disable";
    };
  };
}
