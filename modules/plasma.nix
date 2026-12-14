{ config, lib, ... }:

{
  hardware.graphics.enable = lib.mkDefault config.services.desktopManager.plasma6.enable;

  services = {
    xserver.enable = lib.mkDefault false;    # It's a Wayland config
    
    desktopManager.plasma6 = {
      enable               = lib.mkDefault true;
      enableQt5Integration = lib.mkDefault true;
    };

    displayManager = lib.mkIf config.services.desktopManager.plasma6.enable {
      sddm = {
        enable = lib.mkDefault true;
        theme  = lib.mkDefault "breeze";

        wayland = {
          enable     = lib.mkDefault true;
          compositor = lib.mkDefault "kwin";
        };

        autoLogin.relogin = lib.mkDefault false;    # Autologin on boot, but relogin requires password
      };

      autoLogin = {
        enable = lib.mkDefault true;
        user   = lib.mkDefault "hkk";
      };

      defaultSession = lib.mkDefault "plasma";
    };
  };
}
