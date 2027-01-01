{ config, lib, pkgs, ... }:

let
  cfg = config.services.hkk-game-mode;
  profiles = config.home-manager.users.${cfg.user}.programs.steamProfiles.resolved or [];
  needsRapl = game:
    (game.mangoHud.enable or false) &&
    (game.mangoHud.settings.cpu_power or false);

  cmd = "${pkgs.python3}/bin/python3 -IB ${./rapl.py}";
  access = "hkk-game-rapl-access.service";
in
{
  config = lib.mkIf (cfg.enable && lib.any needsRapl profiles) {
    users.groups.gamemode.members = [ cfg.user ];

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "hkk-rapl" ''
        exec ${cmd} run "$@"
      '')
    ];

    systemd.sockets.hkk-game-rapl = {
      wantedBy = [ "sockets.target" ];
      listenStreams = [ "/run/hkk-game-rapl.sock" ];
      socketConfig = {
        Accept       = true;
        SocketUser   = cfg.user;
        SocketMode   = "0600";
        RemoveOnStop = true;
      };
    };

    systemd.services."hkk-game-rapl@" = {
      requires = [ access ];
      after    = [ access ];
      serviceConfig = {
        User             = cfg.user;
        StandardInput    = "socket";
        StandardOutput   = "journal";
        ExecStart        = "${cmd} watch";
        NoNewPrivileges  = true;
      };
    };

    systemd.services.hkk-game-rapl-access = {
      unitConfig.StopWhenUnneeded = true;
      serviceConfig = {
        Type                  = "oneshot";
        RemainAfterExit       = true;
        ExecStart             = "${cmd} grant";
        ExecStopPost          = "${cmd} restore";
        CapabilityBoundingSet = [ "CAP_CHOWN" ];
        NoNewPrivileges       = true;
        ProtectHome           = true;
        ProtectSystem         = "strict";
      };
    };
  };
}