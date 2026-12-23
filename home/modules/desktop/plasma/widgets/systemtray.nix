{ config, osConfig, lib, ... }:

let
  inherit (lib) mkDefault mkOption types;
  option = type: mkOption { inherit type; };

  vpnItems = lib.optional (
    config.programs.plasma.enable && 
    osConfig.services.strongswan.enable  
  ) "org.hkk.ipsec" ; 
in
{
  options.hkk.plasma.widgets.systemtray = {
    name = option types.str;

    # https://invent.kde.org/plasma/plasma-workspace/-/blob/master/applets/systemtray/main.xml
    config.General = {
      extraItems              = option (types.listOf types.str);
      disabledStatusNotifiers = option (types.listOf types.str);
      hiddenItems             = option (types.listOf types.str);
      shownItems              = option (types.listOf types.str);
      showAllItems            = option types.bool;
      knownItems              = option (types.listOf types.str);
      iconOrder               = option (types.listOf types.str);
      manualIconOrder         = option types.bool;
      reverseIconOrder        = option types.bool;
      scaleIconsToFit         = option types.bool;
      iconSize                = option (types.enum [ 0 1 ]);
      iconSpacing             = option types.ints.positive;
      pin                     = option types.bool;
    };
  };

  config.hkk.plasma.widgets.systemtray = {
    name = lib.mkDefault "org.kde.plasma.systemtray";

    # Widgets available for system tray are listed here: 
    # ~/.config/plasma-org.kde.plasma.desktop-appletsrc

    config.General = {
      extraItems              = mkDefault (vpnItems ++ []);
      disabledStatusNotifiers = mkDefault [];
      hiddenItems             = mkDefault [ "org.kde.merkuro.contact.applet" ];
      shownItems              = mkDefault [ ];
      showAllItems            = mkDefault false;
      knownItems              = mkDefault [];
      iconOrder               = mkDefault [];
      manualIconOrder         = mkDefault false;
      reverseIconOrder        = mkDefault true;
      scaleIconsToFit         = mkDefault false;
      iconSize                = mkDefault 1;
      iconSpacing             = mkDefault 2;
      pin                     = mkDefault false;
    };
  };
}
