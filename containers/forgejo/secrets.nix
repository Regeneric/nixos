{ config, lib, ... }:

let
  cfg = config.networking.forgejo;
  secret = key: {
    inherit key;
    sopsFile     = ../../secrets/common.yaml;
    mode         = "0400";
    restartUnits = [ "container@forgejo.service" ];
  };

  mount = name: {
    hostPath   = config.sops.secrets."forgejo/${name}".path;
    isReadOnly = true;
  };
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets = {
      "forgejo/password" = secret "forgejo/password";
    } // lib.listToAttrs (map (key:
      lib.nameValuePair "forgejo/ssh-${key}" (secret "ssh-${key}.pub")
    ) cfg.admin.sshKeys);

    systemd.services."container@forgejo".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

    containers.forgejo.bindMounts = {
      "/run/forgejo-password" = mount "password";
    } // lib.listToAttrs (map (key:
      lib.nameValuePair "/run/forgejo-ssh-${key}" (mount "ssh-${key}")
    ) cfg.admin.sshKeys);
  };
}