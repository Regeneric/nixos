{ pkgs, ... }:

{
  hardware.battery.chargeThresholds.enable = false;

  systemd.services.hkk-peripherals = {
    description = "Wireless peripheral battery levels";
    wantedBy    = [ "multi-user.target" ];
    path        = [ pkgs.headsetcontrol ];

    serviceConfig = {
      DynamicUser         = true;
      User                = "hkk-battery";
      SupplementaryGroups = [ "hid" ];
      RuntimeDirectory    = "hkk-peripherals";
      ExecStart           = "${pkgs.python3}/bin/python3 -IB ${./peripherals.py}";
      Restart             = "on-failure";
      RestartSec          = 5;
      ProtectHome         = true;
      NoNewPrivileges     = true;
    };
  };
}