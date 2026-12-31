{ config, lib, pkgs, ... }:

{
  options.hkk.desktop.fileManager = lib.mkOption {
    type = lib.types.enum [ "thunar" ];
  };

  config = lib.mkIf (config.hkk.desktop.fileManager == "thunar") {
    programs.thunar.enable     = true;
    programs.thunar.plugins    = [ pkgs.thunar-archive-plugin ];
    environment.systemPackages = [ pkgs.file-roller ];
    services.gvfs.enable       = lib.mkDefault true;    # Network drives
    services.tumbler.enable    = lib.mkDefault true;    # Thumbnails

    systemd.services.home-manager-hkk.environment.GIO_USE_VFS = "local";
  };
}