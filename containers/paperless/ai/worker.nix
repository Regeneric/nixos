{ config, lib, pkgs, ... }:

let
  cfg = config.networking.paperless;
  ct  = config.containers.paperless.config;
  app = ct.services.paperless;
  dir = "/run/paperless-codex";
  uid = toString ct.users.users.${app.user}.uid;
in
{
  config = lib.mkIf (cfg.enable && cfg.ai.enable) {
    systemd.sockets.paperless-analyze = {
      wantedBy = [ "sockets.target" ];
      before   = [ "container@paperless.service" ];
      listenStreams = [ "${dir}/analyze.sock" ];
      socketConfig = {
        Accept         = true;
        MaxConnections = 1;
        ExecStartPost  = "${pkgs.coreutils}/bin/chown +${uid} ${dir}/analyze.sock";
        SocketMode     = "0600";
        DirectoryMode  = "0711";
        RemoveOnStop   = true;
      };
    };

    systemd.services."paperless-analyze@".serviceConfig = {
      User            = "paperless-codex";
      ExecStart       = "/run/current-system/sw/bin/paperless-analyze";
      StandardInput   = "socket";
      StandardOutput  = "socket";
      StandardError   = "journal";
      RuntimeMaxSec   = 210;
      PrivateTmp      = true;
      NoNewPrivileges = true;
    };

    containers.paperless = {
      bindMounts.${dir} = {
        hostPath   = dir;
        isReadOnly = true;
      };

      config.systemd = {
        timers.paperless-ai = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnBootSec         = "90s";
            OnUnitInactiveSec = "2min";
          };
        };

        services.paperless-ai = {
          requires = [ "paperless-scheduler.service" ];
          after    = [ "paperless-scheduler.service" ];
          environment = ct.systemd.services.paperless-scheduler.environment // {
            HKK_AI_TAG    = cfg.ai.triggerTag;
            HKK_AI_OWNER  = cfg.admin.name;
            HKK_AI_SOCKET = "${dir}/analyze.sock";
            HKK_AI_SCHEMA = "${./analyze.py}";
          };
          serviceConfig = {
            Type            = "oneshot";
            User            = app.user;
            Group           = app.group;
            EnvironmentFile = ct.systemd.services.paperless-scheduler.serviceConfig.EnvironmentFile;
            LoadCredential  = "ai-token:/run/paperless-ai";
            StateDirectory  = "paperless-ai";
            TimeoutStartSec = 240;
          };
          script = ''
            ${lib.getExe app.package} shell < ${./worker.py}
          '';
        };
      };
    };
  };
}