{ config, lib, pkgs, ... }:

{
  options.hkk.desktop.environment = lib.mkOption {
    type = lib.types.enum [ "hyprland" ];
  };

  config = lib.mkIf (config.hkk.desktop.environment == "hyprland") {
    hkk.desktop = {
      terminal    = lib.mkDefault "foot";
      fileManager = lib.mkDefault "thunar";
    };
    
    programs.hyprland.enable = true;
    security.pam.services.login.kwallet.enable = true;

    environment.systemPackages = with pkgs.kdePackages; [
      kwallet-pam
      kwalletmanager
    ];

    xdg.portal = {
      extraPortals = [ pkgs.kdePackages.kwallet ];

      config.hyprland = {
        default = lib.mkDefault [ "hyprland" "gtk" ];
        "org.freedesktop.impl.portal.Secret" = lib.mkDefault "kwallet";
      };
    };
  };
}