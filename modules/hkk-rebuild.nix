{ config, lib, pkgs, ... }:

let
  cfg = config.hkk.snapshotGenerations;

  tool = import ../packages/hkk-rebuild {
    inherit pkgs;

    nixPackage     = config.nix.package;
    systemdPackage = config.systemd.package;

    inherit (cfg) keep minimum freePercent;
  };
in
{
  options.hkk.snapshotGenerations = {
    keep = lib.mkOption {
      type    = lib.types.ints.positive;
      default = 10;
    };

    minimum = lib.mkOption {
      type    = lib.types.ints.positive;
      default = 3;
    };

    freePercent = lib.mkOption {
      type    = lib.types.ints.between 0 99;
      default = 20;
    };

    guard = lib.mkEnableOption "guard against unjournaled NixOS activation" // {
      default = true;
    };
  };

  config = {
    assertions = [{
      assertion = cfg.minimum <= cfg.keep;
      message   = "hkk.snapshotGenerations.minimum must not exceed keep";
    }];

    environment.systemPackages = [ tool ];

    system.preSwitchChecks.hkk = lib.mkIf cfg.guard ''
      ${lib.getExe tool} guard "$1" "$2"
    '';

    systemd.services.hkk-snapshot-boot = {
      after = [ "multi-user.target" ];

      unitConfig.RequiresMountsFor =
        "/nix /.snapshots /home/.snapshots";

      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe tool} boot-complete";
      };
    };

    systemd.timers.hkk-snapshot-boot = {
      wantedBy = [ "timers.target" ];

      timerConfig = {
        OnBootSec = "2min";
        OnUnitInactiveSec = "1min";
      };
    };

    systemd.services.hkk-snapshot-cleanup = {
      unitConfig.RequiresMountsFor =
        "/nix /.snapshots /home/.snapshots";

      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe tool} cleanup-auto";
      };
    };

    systemd.timers.hkk-snapshot-cleanup = {
      wantedBy = [ "timers.target" ];

      timerConfig = {
        OnCalendar = "daily";
        Persistent = true;
      };
    };
  };
}
