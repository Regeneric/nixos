{ config, lib, ... }:

let
  cfg      = config.networking.karakeep;
  services = config.containers.karakeep.config.services;
  template = config.sops.templates."karakeep.env";

  secret = {
    owner = "root";
    group = "root";
    mode  = "0400";
  };
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets = {
      "karakeep/nextauth-secret"  = secret;
      "karakeep/meili-master-key" = secret;

      "karakeep/password" = secret // {
        sopsFile = ../../secrets/common.yaml;
      };
    };

    sops.templates."karakeep.env" = secret // {
      restartUnits = [ "container@karakeep.service" ];

      content = ''
        NEXTAUTH_SECRET=${config.sops.placeholder."karakeep/nextauth-secret"}
        MEILI_MASTER_KEY=${config.sops.placeholder."karakeep/meili-master-key"}
      '';
    };

    systemd.services."container@karakeep".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

    containers.karakeep.bindMounts = {
      ${services.karakeep.environmentFile} = {
        hostPath   = template.path;
        isReadOnly = true;
      };

      "/run/karakeep-password" = {
        hostPath   = config.sops.secrets."karakeep/password".path;
        isReadOnly = true;
      };

      ${services.meilisearch.masterKeyFile} = {
        hostPath   = config.sops.secrets."karakeep/meili-master-key".path;
        isReadOnly = true;
      };
    };
  };
}