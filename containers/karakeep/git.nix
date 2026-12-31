{ config, lib, pkgs, ... }:

let
  keep  = config.networking.karakeep;
  cfg   = keep.git;
  forge = config.networking.forgejo;
  web   = import ./web.nix keep;
  dest  = import ../forgejo/web.nix forge;
  link  = forge.enable && forge.karakeep.enable;
  token = lib.optional link "forgejo-karakeep-token.service";
  dir   = "${cfg.mount}/archives/karakeep";
  mountCheck = {
    RequiresMountsFor = cfg.mount;
    AssertPathIsMountPoint = cfg.mount;
  };
in
{
  options.networking.karakeep.git = {
    enable = lib.mkEnableOption "Archive tagged Git repositories in Forgejo";
    user   = lib.mkOption { type = lib.types.nonEmptyStr; };

    mount = lib.mkOption { type = lib.types.pathWith { absolute = true; inStore = false; }; };

    providers = lib.mkOption {
      type = lib.types.attrsOf (lib.types.enum [
        "github" "gitlab" "bitbucket" "forgejo" "gitea"
      ]);
      default = {};
    };
  };

  config = lib.mkIf (keep.enable && cfg.enable) {
    assertions = [{
      assertion = keep.https && (!link || forge.https);
      message   = "Git archiving requires HTTPS for Karakeep and Forgejo.";
    }];

    sops.secrets."karakeep/git-api-key".mode = "0400";

    containers.karakeep.config = { pkgs, ... }: {
      services.karakeep.package = pkgs.karakeep.overrideAttrs (old: {
        patches = (old.patches or []) ++ [ ../../patches/karakeep/zip.patch ];
      });
    };

    systemd.services.karakeep-git-dir = {
      unitConfig = mountCheck;
      serviceConfig = {
        Type = "oneshot";
        User = cfg.user;
        UMask = "0077";
        PrivateNetwork = true;
        ExecStart = "${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg dir}";
      };
    };

    systemd.services.karakeep-git = {
      description = "Archive Git repositories tagged in Karakeep";
      unitConfig = mountCheck;
      requires = [ "karakeep-git-dir.service" ];
      requisite = [ "container@karakeep.service" ];
      after = [ "karakeep-git-dir.service" "container@karakeep.service" "network-online.target" ] ++ token;
      wants = [ "network-online.target" ] ++ token;
      path = [ pkgs.git ];

      environment = {
        API                 = "${web.baseURL}/api/v1";
        FORGEJO_HOST        = lib.optionalString link dest.domain;
        FORGEJO_USER        = lib.optionalString link forge.admin.name;
        PROVIDERS           = builtins.toJSON cfg.providers;
        GIT_TERMINAL_PROMPT = "0";
        GIT_CONFIG_NOSYSTEM = "1";
        GIT_CONFIG_GLOBAL   = "/dev/null";
        GIT_ALLOW_PROTOCOL  = "https";
      };

      serviceConfig = {
        Type = "oneshot";
        User = cfg.user;
        UMask = "0077";
        WorkingDirectory = dir;
        ReadWritePaths = [ dir ];
        SetCredential = "forgejo:";
        LoadCredential = [
          "api:${config.sops.secrets."karakeep/git-api-key".path}"
        ] ++ lib.optional link "forgejo:/run/forgejo-karakeep-token/token";
        ExecStart = "${pkgs.python3}/bin/python3 -IB ${./git.py}";
        TimeoutStartSec = "1h";
        ProtectSystem = "strict";
        ProtectHome = true;
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
      };
    };

    systemd.timers.karakeep-git = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitInactiveSec = "5min";
      };
    };
  };
}
