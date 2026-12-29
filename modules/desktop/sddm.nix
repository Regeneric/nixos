{ config, lib, ... }:

{
  imports = [ ./caelestia/sddm ];

  services.displayManager = {
    defaultSession = lib.mkDefault config.hkk.desktop.environment;

    sddm = {
      enable            = lib.mkDefault true;
      wayland.enable    = lib.mkDefault true;
      autoLogin.relogin = lib.mkDefault false;
    };

    autoLogin = {
      enable = lib.mkDefault true;
      user   = lib.mkDefault "hkk";
    };
  };
}