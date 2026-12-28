{ config, lib, ... }:

let
  cfg      = config.networking.searxng;
  envFile  = config.containers.searxng.config.services.searx.environmentFile;
  template = config.sops.templates."searxng.env";
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets."searxng/secret-key" = {
      owner = "root";
      group = "root";
      mode  = "0400";
    };

    sops.templates."searxng.env" = {
      owner = "root";
      group = "root";
      mode  = "0400";

      restartUnits = [ "container@searxng.service" ];

      content = ''
        SEARX_SECRET_KEY=${config.sops.placeholder."searxng/secret-key"}
      '';
    };

    systemd.services."container@searxng".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

    containers.searxng.bindMounts.${envFile} = {
      hostPath   = template.path;
      isReadOnly = true;
    };
  };
}