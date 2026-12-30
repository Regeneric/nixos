{ config, lib, ... }:

let
  password = config.sops.secrets."beszel/password";
in
{
  config = lib.mkIf config.networking.beszel.enable {
    sops.secrets."beszel/password" = {
      sopsFile     = ../../secrets/common.yaml;
      mode         = "0400";
      restartUnits = [ "container@beszel.service" ];
    };

    systemd.services."container@beszel".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

    containers.beszel.bindMounts."/run/beszel-password" = {
      hostPath   = password.path;
      isReadOnly = true;
    };
  };
}