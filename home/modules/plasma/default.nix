{ config, lib, osConfig, ... }:

let
  gtkTheme = {
    value     = "Breeze-Dark";
    immutable = false;
  };
in
{
  imports = [
    ./baloo.nix
    ./display.nix
    ./kscreenlocker.nix
    ./kwallet.nix
    ./mouse.nix
    ./notifications.nix
    ./plasma-look.nix
    ./plasma-panels.nix
    ./powerdevil.nix
    ./spectacle.nix
    ./touchpad.nix

    ./widgets/plasma-ipsec.nix
  ];

  programs.plasma = {
    enable                = lib.mkDefault osConfig.services.desktopManager.plasma6.enable;
    overrideConfig        = lib.mkDefault true;
    immutableByDefault    = lib.mkDefault true;
    workspace.widgetStyle = lib.mkDefault "breeze";

    configFile = {
      "gtk-3.0/settings.ini".Settings.gtk-theme-name = gtkTheme;
      "gtk-4.0/settings.ini".Settings.gtk-theme-name = gtkTheme;
    };
  };

  dconf.settings."org/gnome/desktop/interface" = lib.mkIf config.programs.plasma.enable {
    gtk-theme    = gtkTheme.value;
    color-scheme = "prefer-dark";
  };
}
