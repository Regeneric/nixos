{ config, lib, pkgs, ... }:

let
  keep = config.networking.karakeep;
  cfg  = keep.github;
  web  = import ./web.nix keep;
  dir  = "${cfg.mount}/archives/github";
  key  = config.sops.secrets."karakeep/github-api-key";
  unit = "karakeep-github-dir.service";
  mountCheck = {
    RequiresMountsFor         = cfg.mount;
    ConditionPathIsMountPoint = cfg.mount;
  };
in
{
  options.networking.karakeep.github = {
    enable = lib.mkEnableOption "Archive tagged GitHub repositories";
    user   = lib.mkOption { type = lib.types.str; };
    mount  = lib.mkOption { type = lib.types.pathWith { absolute = true; inStore = false; }; };
  };

  config = lib.mkIf (keep.enable && cfg.enable) {
    assertions = [{
      assertion = keep.https;
      message   = "Karakeep GitHub archiving requires HTTPS.";
    }];

    sops.secrets."karakeep/github-api-key".mode = "0400";

    containers.karakeep.config = { pkgs, ... }: {
      services.karakeep.package = pkgs.karakeep.overrideAttrs (old: {
        patches = (old.patches or []) ++ [ ../../patches/karakeep/zip.patch ];
      });
    };

    systemd.services.karakeep-github-dir = {
      unitConfig = mountCheck;

      serviceConfig = {
        Type           = "oneshot";
        User           = cfg.user;
        UMask          = "0077";
        PrivateNetwork = true;
        ExecStart      = "${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg dir}";
      };
    };

    systemd.services.karakeep-github = {
      description = "Archive GitHub links tagged in Karakeep";
      requires    = [ unit ];
      wants       = [ "network-online.target" ];
      after       = [ unit "container@karakeep.service" "network-online.target" ];
      path        = [ pkgs.git ];

      environment = {
        API                 = "${web.baseURL}/api/v1";
        XDG_CONFIG_HOME     = "/var/empty";
        GIT_TERMINAL_PROMPT = "0";
        GIT_CONFIG_NOSYSTEM = "1";
        GIT_CONFIG_GLOBAL   = "/dev/null";
        GIT_ALLOW_PROTOCOL  = "https";
      };

      unitConfig = mountCheck;

      serviceConfig = {
        Type             = "oneshot";
        User             = cfg.user;
        UMask            = "0077";
        WorkingDirectory = dir;
        ReadWritePaths   = [ dir ];
        LoadCredential   = "api:${key.path}";
        ExecStart        = "${pkgs.python3}/bin/python3 -I -B ${./github.py}";
        TimeoutStartSec  = "1h";
        ProtectSystem    = "strict";
        ProtectHome      = true;
        NoNewPrivileges  = true;
        PrivateTmp       = true;
        PrivateDevices   = true;
      };
    };

    systemd.timers.karakeep-github = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec         = "2min";
        OnUnitInactiveSec = "5min";
      };
    };
  };
}