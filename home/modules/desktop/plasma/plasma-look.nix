{ config, lib, pkgs, ... }:

{
  home.packages = lib.optionals config.programs.plasma.enable [
    # Packages to install if Plasma is enabled
  ];

  programs.plasma = {
    workspace = {
      theme              = lib.mkDefault "breeze-dark";
      colorScheme        = lib.mkDefault "BreezeDark";
      iconTheme          = lib.mkDefault "breeze-dark";
      # splashScreen.theme = lib.mkDefault "com.github.vinceliuice.WhiteSur-dark";

      wallpaper         = lib.mkDefault [
        "${../../../../assets/wallpapers/akira1.png}"
      ];
      wallpaperFillMode = lib.mkDefault "preserveAspectCrop";

      cursor = {
        theme = lib.mkDefault "Breeze_Snow";
        size  = lib.mkDefault 24;
      };
    };

    kwin = {
      borderlessMaximizedWindows = lib.mkDefault true;
    };

    configFile."kwinrc" = {
      ElectricBorders = {
        TopLeft     = lib.mkDefault "None";
        TopRight    = lib.mkDefault "None";
        BottomLeft  = lib.mkDefault "None";
        BottomRight = lib.mkDefault "None";
      };

      # Overview binds the top-left corner separately. 9 is KWin's ElectricNone.
      "Effect-overview".BorderActivate = lib.mkDefault 9;
    };

    fonts = {
      general = {
        family    = lib.mkDefault "Noto Sans";
        pointSize = lib.mkDefault 10;
      };

      fixedWidth = {
        family    = lib.mkDefault "JetBrainsMono Nerd Font Mono";
        pointSize = lib.mkDefault 10;
      };

      small = {
        family    = lib.mkDefault "Noto Sans";
        pointSize = lib.mkDefault 8;
      };

      toolbar = {
        family    = lib.mkDefault "Noto Sans";
        pointSize = lib.mkDefault 10;
      };

      menu = {
        family    = lib.mkDefault "Noto Sans";
        pointSize = lib.mkDefault 10;
      };

      windowTitle = {
        family    = lib.mkDefault "Noto Sans";
        pointSize = lib.mkDefault 10;
      };
    };
  };
}
