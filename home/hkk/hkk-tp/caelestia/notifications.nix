{
  programs.caelestia.notifications = {
    screenshots = false;

    blockedApps = [
      "vesktop"
      "discord"
    ];

    focus = {
      enable          = true;
      defaultDuration = 30;
      durations       = [ 15 30 60 120 ];

      # Selected by default
      defaultMutedApps = [
        "steam"
        "vesktop"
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
    };
  };
}
