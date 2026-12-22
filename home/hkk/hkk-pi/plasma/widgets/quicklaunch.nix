{ config, ... }:

{
  config.hkk.plasma.widgets.quicklaunch = {
    config.General = {
      launcherUrls = [
        "file:///etc/profiles/per-user/hkk/share/applications/brave-origin.desktop"
        "file:///run/current-system/sw/share/applications/org.kde.dolphin.desktop"
        "file:///run/current-system/sw/share/applications/org.kde.konsole.desktop"
      ];
    };
  };
}