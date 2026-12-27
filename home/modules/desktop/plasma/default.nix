{ config, lib, osConfig, ... }:

{
  imports = [
    ./baloo.nix
    ./display.nix
    ./gtk.nix
    ./kscreenlocker.nix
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
  };
}