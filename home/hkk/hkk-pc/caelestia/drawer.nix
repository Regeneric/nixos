{
  programs.caelestia = {
    extraShellPatches = [
      ../../../../patches/caelestia/steam-app-id.patch
    ];

    settings.launcher = {
      favouriteApps = [ 
        "brave-origin" 
        "vesktop" 
        "steam"
        "spotify"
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
        "org.kde.kwalletmanager"
        "com.saivert.pwvucontrol"
        "blueman-adapters"
        "blueman-manager"

        # "2299900"   # Felvidek - Steam App ID
        "steam://"    # All Steam games shortcuts
      ];

      maxShown = 7;
    };
  };
}