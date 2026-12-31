{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;
  helper = pkgs.writeShellScript "caelestia-system" ''
    export PATH=${lib.makeBinPath [ pkgs.systemd pkgs.libnotify pkgs.nix ]}
    exec ${pkgs.python3}/bin/python3 -IsB ${./system.py} "$@"
  '';
in
{
  options.programs.caelestia.system = {
    dashboard     = lib.mkEnableOption "NixOS dashboard in Caelestia";
    notifications = lib.mkEnableOption "service and container failure and recovery notifications";
  };

  config = lib.mkIf cfg.enable {
    programs.caelestia.extraShellPatches = lib.mkOrder 1900 (
      lib.optional cfg.system.notifications ../../../../../patches/caelestia/service-icon.patch
      ++ lib.optional cfg.system.dashboard
        (pkgs.replaceVars ../../../../../patches/caelestia/system.patch {
          inherit helper;
          presenting = if cfg.presentation.enable then "Notifs.presenting" else "false";
        })
    );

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
