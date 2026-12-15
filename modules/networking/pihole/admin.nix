{ config, lib, ... }:

let
  cfg         = config.networking.pihole;
  hostAddress = config.containers.pihole.hostAddress;
  envFile     = "/run/pihole-admin.env";
  port        = if cfg.https then 443 else 80;
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets."pihole/password" = {
      sopsFile = ../../../secrets/common.yaml;
      owner    = "root";
      group    = "root";
      mode     = "0400";
    };

    sops.templates."pihole-admin.env" = {
      owner = "root";
      group = "root";
      mode  = "0400";

      restartUnits = [ "container@pihole.service" ];

      content = ''
        FTLCONF_webserver_api_password='${config.sops.placeholder."pihole/password"}'
      '';
    };

    systemd.services."container@pihole" = {
      after = lib.optional config.sops.useSystemdActivation
        "sops-install-secrets.service";
    };

    containers.pihole = {
      bindMounts.${envFile} = {
        hostPath   = config.sops.templates."pihole-admin.env".path;
        isReadOnly = true;
      };

      config = {
        services.pihole-ftl.settings.webserver.acl = lib.mkDefault "+127.0.0.1,+[::1],+${hostAddress}";

        systemd.services.pihole-ftl.serviceConfig = {
          EnvironmentFile = envFile;
        };

        networking.firewall.extraInputRules = lib.replaceStrings
          [ "@hostAddress@" "@port@" ]
          [ hostAddress (toString port) ]
          (builtins.readFile ./admin.nft);
      };
    };
  };
}
