{ 
  programs.plasma.display.outputs."eDP-1" = {
    mode               = "1920x1200@60";
    scale              = "1.1";
    rotation           = "none";
    colorProfileSource = "sRGB";
    maxbpc             = "automatic";
    colorPowerTradeoff = "preferAccuracy";
    vrrpolicy          = "never"; 
  };
}
