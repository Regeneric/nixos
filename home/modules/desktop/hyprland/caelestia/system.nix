{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;

  script = name: file: pkgs.writeShellScript "caelestia-${name}" ''
    export PATH=${lib.makeBinPath [ pkgs.systemd pkgs.libnotify pkgs.nix ]}
    exec ${pkgs.python3}/bin/python3 -IsB ${file} "$@"
  '';

  helper   = script "system" ./system.py;
  rebuilds = script "rebuilds" ./rebuilds.py;
in
{
  options.programs.caelestia.system = {
    dashboard     = lib.mkEnableOption "NixOS dashboard in Caelestia";
    notifications = lib.mkEnableOption "service and rebuild notifications";
  };

  config = lib.mkIf cfg.enable {
    programs.caelestia.extraShellPatches = lib.mkOrder 1900 (
      lib.optional cfg.system.notifications ../../../../../patches/caelestia/service-icon.patch
      ++ lib.optionals cfg.system.dashboard [
        (pkgs.replaceVars ../../../../../patches/caelestia/system.patch {
          inherit helper;
          presenting = if cfg.presentation.enable then "Notifs.presenting" else "false";
        })
        (pkgs.replaceVars ../../../../../patches/caelestia/rebuilds.patch {
          inherit rebuilds;
        })
      ]
    );

    systemd.user.paths.caelestia-rebuild = lib.mkIf cfg.system.notifications {
      Unit.PartOf = [ cfg.systemd.target ];
      Path.PathChanged = "/nix/var/hkk-rebuilds.json";
      Install.WantedBy = [ cfg.systemd.target ];
    };

    systemd.user.services.caelestia-rebuild = lib.mkIf cfg.system.notifications {
      Unit.After = [ "caelestia.service" ];
      Service = {
        Type = "oneshot";
        ExecStart = "${rebuilds} notify";
      };
    };

    systemd.user.services.caelestia-health = lib.mkIf cfg.system.notifications {
      Unit = {
        Description = "Notify about failed and recovered systemd services";
        PartOf      = [ cfg.systemd.target ];
        After       = [ "caelestia.service" ];
      };
      Service = {
        ExecStart  = "${helper} watch";
        Restart    = "on-failure";
        RestartSec = 10;
      };
      Install.WantedBy = [ cfg.systemd.target ];
    };
  };
}