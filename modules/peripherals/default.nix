{ config, lib, pkgs, ... }:

{
  options.services.hkk-peripherals.enable =
    lib.mkEnableOption "battery monitoring for wireless peripherals";

  config = lib.mkIf config.services.hkk-peripherals.enable {
    systemd.services.hkk-peripherals = {
      description = "Wireless peripheral battery levels";
      wantedBy    = [ "multi-user.target" ];
      path        = [ pkgs.headsetcontrol ];

      serviceConfig = {
        DynamicUser         = true;
        User                = "hkk-battery";
        SupplementaryGroups = lib.optional (config.users.groups ? hid) "hid";
        RuntimeDirectory    = "hkk-peripherals";
        ExecStart           = "${pkgs.python3}/bin/python3 -IB ${./peripherals.py}";
        Restart             = "on-failure";
        RestartSec          = 5;
        ProtectHome         = true;
        NoNewPrivileges     = true;
      };
    };
  };
}