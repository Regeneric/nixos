{ config, lib, ... }:

let
  cfg      = config.networking.miniflux;
  envFile  = config.containers.miniflux.config.services.miniflux.adminCredentialsFile;
  template = config.sops.templates."miniflux.env";
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets."miniflux/password" = {
      sopsFile = ../../secrets/common.yaml;
      owner    = "root";
      group    = "root";
      mode     = "0400";
    };

    sops.templates."miniflux.env" = {
      owner = "root";
      group = "root";
      mode  = "0400";

      restartUnits = [ "container@miniflux.service" ];

      content = ''
        ADMIN_USERNAME=hkk
        ADMIN_PASSWORD=${config.sops.placeholder."miniflux/password"}
      '';
    };

    systemd.services."container@miniflux".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

    containers.miniflux.bindMounts.${envFile} = {
      hostPath   = template.path;
      isReadOnly = true;
    };
  };
}