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

  systemd.user.services.mpris-proxy = lib.mkIf config.hardware.bluetooth.enable {
    wantedBy = [ "graphical-session.target" ];
    partOf   = [ "graphical-session.target" ];
  };
}