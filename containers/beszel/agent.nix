{ config, lib, pkgs, ... }:

let
  socketDir = "/run/beszel-agent";
  keys      = "/var/lib/beszel-keys";
  gid       = 45876;
in
{
  imports = [ ./monitoring.nix ];

  config = lib.mkIf config.networking.beszel.enable {
    users.groups.beszel-agent.gid = gid;

    # Keep the directory mounted across agent restarts.
    systemd.tmpfiles.rules = [
      "d ${socketDir} 0750 beszel-agent beszel-agent -"
    ];

    systemd.services.beszel-keys = {
      description = "Initialize the local Beszel Hub identity";
      
      serviceConfig = {
        Type               = "oneshot";
        RemainAfterExit    = true;
        StateDirectory     = "beszel-keys";
        StateDirectoryMode = "0700";
        UMask              = "0077";
      };

      script = ''
        cd ${keys}
        if [ ! -e id_ed25519 ]; then
          ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -f id_ed25519
        fi
        ${pkgs.openssh}/bin/ssh-keygen -y -f id_ed25519 > id_ed25519.pub
      '';
    };

    services.beszel.agent = {
      enable = true;
      environment = {
        LISTEN   = "${socketDir}/agent.sock";
        KEY_FILE = "/run/credentials/beszel-agent.service/hub.pub";
      };
    };

    systemd.services.beszel-agent = {
      requires = [ "beszel-keys.service" ];
      after    = [ "beszel-keys.service" ];

      serviceConfig = {
        LoadCredential = [ "hub.pub:${keys}/id_ed25519.pub" ];
        ReadWritePaths = [ socketDir ];
        UMask = lib.mkForce "0007";
      };
    };

    systemd.services."container@beszel" = {
      requires = [ "beszel-keys.service" ];
      wants    = [ "beszel-agent.service" ];
      after    = [ "beszel-keys.service" "beszel-agent.service" ];
    };

    containers.beszel = {
      bindMounts = {
        ${socketDir} = {
          hostPath   = socketDir;
          isReadOnly = true;
        };

        "/run/beszel-key" = {
          hostPath   = "${keys}/id_ed25519";
          isReadOnly = true;
        };
      };

      config = {
        users.groups.beszel-agent = { inherit gid; };
        systemd.services.beszel-hub.serviceConfig.SupplementaryGroups = [ "beszel-agent" ];
      };
    };
  };
}