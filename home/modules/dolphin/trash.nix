{ config, lib, pkgs, ... }:

let
  cfg   = config.hkk.dolphin.trash;
  trash = "${config.xdg.dataHome}/Trash";
  group = lib.escape [ "/" ] trash;
  exec  = lib.hm.strings.escapeSystemdExecArgs;
in
{
  options.hkk.dolphin.trash = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Manage KDE trash settings and automatic cleanup.";
    };

    retentionDays = lib.mkOption {
      type        = lib.types.ints.positive;
      default     = 30;
      description = "Maximum trash retention days.";
    };

    maxSizePercent = lib.mkOption {
      type        = lib.types.ints.between 1 100;
      default     = 2;
      description = "Maximum trash size as a percentage of filesystem capacity.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.plasma.configFile."ktrashrc".${group} = {
      UseTimeLimit       = lib.mkDefault true;
      Days               = lib.mkDefault cfg.retentionDays;
      UseSizeLimit       = lib.mkDefault true;
      Percent            = lib.mkDefault cfg.maxSizePercent;
      LimitReachedAction = 1;
    };

    systemd.user.services.hkk-trash-cleanup = {
      Unit = {
        Description              = "Remove expired items from the trash";
        ConditionPathIsDirectory = "${trash}/info";
      };

      Service = {
        Type = "oneshot";

        ExecStart = exec [
          "${pkgs.trash-cli}/bin/trash-empty"
          "--trash-dir"
          trash
          "-f"
          (toString cfg.retentionDays)
        ];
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
