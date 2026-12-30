{ config, lib, ... }:

{
  hardware.bluetooth = {
    enable      = lib.mkDefault true;
    powerOnBoot = lib.mkDefault true;

    settings = {
      General = {
        ControllerMode = lib.mkDefault "dual";
      };
    };
  };

  services.blueman.enable = lib.mkDefault (
    config.hardware.bluetooth.enable && config.hkk.desktop.environment == "hyprland"
  );

  systemd.user.services.blueman-applet = lib.mkIf config.services.blueman.enable {
    wantedBy = [ "graphical-session.target" ];
    partOf   = [ "graphical-session.target" ];
  };

  systemd.user.services.mpris-proxy = lib.mkIf config.hardware.bluetooth.enable {
    wantedBy = [ "graphical-session.target" ];
    partOf   = [ "graphical-session.target" ];
  };
}