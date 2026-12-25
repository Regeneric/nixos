{ config, lib, pkgs, ... }:

let
  cfg   = config.hkk.trash;
  trash = "${config.xdg.dataHome}/Trash";

  cleanup = pkgs.writeShellScript "hkk-trash-cleanup" ''
    set -euo pipefail

    trash=${lib.escapeShellArg trash}
    days=${toString cfg.retentionDays}

    read -r blocks size < <(${pkgs.coreutils}/bin/stat -f -c '%b %S' "$trash")
    limit=$((blocks * size * ${toString cfg.maxSizePercent} / 100 / 1048576))
    (( limit > 0 )) || limit=1

    ${pkgs.trash-cli}/bin/trash-empty --trash-dir "$trash" -f "$days"
    exec ${pkgs.autotrash}/bin/autotrash --trash-path "$trash" --days "$days" --trash_limit "$limit"
  '';
in
{
  options.hkk.trash = {
    enable = lib.mkOption {
      type    = lib.types.bool;
      default = true;
    };

    retentionDays = lib.mkOption {
      type    = lib.types.ints.positive;
      default = 30;
    };

    maxSizePercent = lib.mkOption {
      type    = lib.types.ints.between 1 100;
      default = 2;
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services.hkk-trash-cleanup = {
      Unit = {
        Description              = "Enforce trash age and size limits";
        ConditionPathIsDirectory = "${trash}/info";
      };

      Service = {
        Type      = "oneshot";
        ExecStart = "${cleanup}";
      };
    };

    systemd.user.timers.hkk-trash-cleanup = {
      Unit.Description = "Daily trash cleanup";

      Timer = {
        OnCalendar = "daily";
        Persistent = true;
      };

      Install.WantedBy = [ "timers.target" ];
    };
  };
}