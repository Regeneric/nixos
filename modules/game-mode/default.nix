{ config, lib, pkgs, ... }:

let
  cfg = config.services.hkk-game-mode;
  ppd = config.services.power-profiles-daemon;
  cmd = "${pkgs.python3}/bin/python3 -IB ${./game-mode.py}";

  names = lib.optionals cfg.containers.enable (builtins.attrNames config.containers);
  units = map (name: "container@${name}.service");
  stop  = lib.subtractLists cfg.containers.exclude names;

  guards = lib.genAttrs (map (name: "container@${name}") stop) (_: {
    unitConfig.ConditionPathExists = "!/run/hkk-game-mode/active";
  });
in
{
  imports = [ ./rapl.nix ];

  options.services.hkk-game-mode = {
    enable = lib.mkEnableOption "game mode integration";

    user = lib.mkOption {
      type = lib.types.nonEmptyStr;
    };

    powerProfile = lib.mkOption {
      type    = lib.types.enum [ "performance" "balanced" "power-saver" ];
      default = "performance";
    };

    containers = {
      enable = lib.mkEnableOption "stop declarative containers while gaming";

      exclude = lib.mkOption {
        type    = lib.types.listOf lib.types.str;
        default = [];
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = ppd.enable;
        message   = "Game mode requires power-profiles-daemon.";
      }
      {
        assertion = builtins.hasAttr cfg.user config.users.users;
        message   = "Game mode requires an existing user.";
      }
    ];

    systemd.sockets.hkk-game-mode = {
      description   = "Game mode control socket";
      wantedBy      = [ "sockets.target" ];
      listenStreams = [ "/run/hkk-game-mode.sock" ];

      socketConfig = {
        Accept       = false;
        SocketUser   = cfg.user;
        SocketMode   = "0600";
        RemoveOnStop = true;
      };
    };

    systemd.services = guards // {
      hkk-game-mode = {
        description = "Game mode for the active desktop";
        requires    = [ "hkk-game-mode.socket" ];
        after       = [ "hkk-game-mode.socket" "power-profiles-daemon.service" ];
        path        = [ pkgs.systemd ppd.package ];

        environment = {
          GAME_PROFILE = cfg.powerProfile;
          GAME_STOP    = builtins.toJSON (units stop);
          GAME_START   = builtins.toJSON (units names);
        };

        serviceConfig = {
          ExecStart            = "${cmd} enter";
          ExecStopPost         = "${cmd} leave";
          RuntimeDirectory     = "hkk-game-mode";
          RuntimeDirectoryMode = "0700";
          TimeoutStopSec       = "5min";
          NoNewPrivileges      = true;
          ProtectHome          = true;
          ProtectSystem        = "strict";
        };
      };
    };
  };
}