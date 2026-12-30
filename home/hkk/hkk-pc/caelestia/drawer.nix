{
  programs.caelestia = {
    extraShellPatches = [
      ../../../../patches/caelestia/steam-app-id.patch
    ];

    settings.launcher = {
      favouriteApps = [ 
        "vesktop" 
        "spotify" 
        "brave-origin"
        "steam"
        "virt-manager"
        "coolercontrol"
        "filelight"
        "saleae-logic-2"
        "org.sigrok.PulseView"
        "codium"
      ];

      hiddenApps = [ 
        "thunar-bulk-rename"
        "footclient"
        "foot-server"
        "gvim"
        "htop"
        "btop"
        "thunar-settings"
        "qt5ct"
        "vim"

        "2299900"    # Felvidek - Steam App ID
      ];

      maxShown = 7;
    };
  };
}