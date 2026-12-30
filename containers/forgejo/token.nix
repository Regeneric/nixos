web:
{ config, lib, pkgs, ... }:

let
  cfg  = config.networking.forgejo;
  keep = config.networking.karakeep;
  run  = "${pkgs.python3}/bin/python3 -IB ${./token.py}";
in
{
  config = lib.mkIf (cfg.enable && cfg.karakeep.enable && keep.enable && keep.git.enable) {
    assertions = [{
      assertion = cfg.https && config.networking.acme.${web.zone}.enable;
      message   = "Karakeep requires HTTPS and an ACME certificate for Forgejo.";
    }];

    systemd.services.forgejo-karakeep-token = {
      description = "Issue a temporary Forgejo token for Karakeep";
      after = [ "container@forgejo.service" ];
      requisite = [ "container@forgejo.service" ];
      unitConfig.StopWhenUnneeded = true;

      environment = {
        FORGEJO_HOST = web.domain;
        FORGEJO_USER = cfg.admin.name;
      };

      serviceConfig = {
        Type                 = "oneshot";
        RemainAfterExit      = true;
        DynamicUser          = true;
        StateDirectory       = "forgejo-karakeep-token";
        StateDirectoryMode   = "0700";
        RuntimeDirectory     = "forgejo-karakeep-token";
        RuntimeDirectoryMode = "0700";
        UMask                = "0077";
        ProtectHome          = true;
        PrivateDevices       = true;
        NoNewPrivileges      = true;
        LoadCredential       = "password:${config.sops.secrets."forgejo/password".path}";
        ExecStart            = "${run} start";
        ExecStopPost         = "${run} stop";
      };
    };
  };
}