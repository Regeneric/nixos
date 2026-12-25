{ config, lib, osConfig, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };

  userApps   = "file://${config.home.profileDirectory}/share/applications";
  systemApps = "file:///run/current-system/sw/share/applications";

  terminal = {
    konsole = "org.kde.konsole.desktop";
    foot    = "foot.desktop";
  }.${osConfig.hkk.desktop.terminal};

  fileManager = builtins.head config.xdg.mimeApps.defaultApplications."inode/directory";
in
{
  options.hkk.plasma.quicklaunch.extraUrls = mkOption {
    type = types.listOf types.str;
    default = [
      "${userApps}/spotify.desktop"    # Spotify
      "${systemApps}/steam.desktop"    # Steam
    ];
  };

  options.hkk.plasma.widgets.quicklaunch = {
    name = option types.str;

    config.General = {
      launcherUrls    = option (types.listOf types.str);
      maxSectionCount = option types.ints.positive;
    };
  };

  config.hkk.plasma.widgets.quicklaunch = {
    name = lib.mkDefault "org.kde.plasma.quicklaunch";

    config.General = {
      launcherUrls = lib.mkDefault ([
        "${userApps}/brave-origin.desktop"    # Brave Origin
        "${systemApps}/${fileManager}"        # File Manager
        "${systemApps}/${terminal}"           # Terminal
      ] ++ config.hkk.plasma.quicklaunch.extraUrls);

      maxSectionCount = lib.mkDefault 1;
    };
  };
}