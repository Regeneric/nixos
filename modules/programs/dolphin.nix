{ config, lib, pkgs, ... }:

let
  plasma  = config.services.desktopManager.plasma6.enable;
  enabled = config.hkk.desktop.fileManager == "dolphin";
in
{
  options.hkk.desktop.fileManager = lib.mkOption {
    type = lib.types.enum [ "dolphin" ];
  };

  # If Dolphin is used outside of Plasma, we need to provide extra packages for it
  config = {
    environment.plasma6.excludePackages = lib.mkIf (plasma && !enabled) (with pkgs.kdePackages; [
      dolphin
      dolphin-plugins
      baloo-widgets
    ]);

    environment.systemPackages = lib.mkIf (enabled && !plasma) (with pkgs.kdePackages; [
      dolphin
      dolphin-plugins
      kio-extras
      kio-fuse
    ]);

    services.udisks2.enable = lib.mkIf enabled (lib.mkDefault true);
  };
}