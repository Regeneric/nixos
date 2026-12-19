{ config, lib, pkgs, ... }:

let
  cfg = config.hkk.rescue;
  summary = "/nix/var/hkk-rescue/installed.json";
  plan = "/run/current-system/hkk-restore/host.json";

  notify = pkgs.writeShellApplication {
    name = "hkk-rescue-notify";
    runtimeInputs = with pkgs; [ coreutils jq libnotify ];
    inheritPath = false;
    text = builtins.readFile ./notify.sh;
  };
in
{
  options.hkk.rescue.notifications = {
    enable = lib.mkEnableOption "Rescue reminders in the graphical session";

    intervalDays = lib.mkOption {
      type = lib.types.ints.positive;
      default = 28;
      description = "Days between periodic Rescue update reminders.";
    };
  };

  config = lib.mkIf cfg.enable {
    hkk.rescue.notifications.enable = lib.mkDefault config.services.desktopManager.plasma6.enable;

    systemd.user.timers.hkk-rescue-notify = lib.mkIf cfg.notifications.enable {
      description = "Check Rescue after login and while the desktop is active";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      timerConfig = {
        OnActiveSec = lib.mkDefault "1min";
        OnCalendar = lib.mkDefault "hourly";
      };
    };

    systemd.user.services.hkk-rescue-notify = lib.mkIf cfg.notifications.enable {
      description = "Check the installed Rescue plan and last update";
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      unitConfig = {
        ConditionUser = "!root";
        ConditionPathExists = [ summary plan ];
      };
      serviceConfig = {
        Type = "oneshot";
        StateDirectory = "hkk-rescue";
        UMask = "0077";
        TimeoutStartSec = "3min";
        ExecStart = "${lib.getExe notify} ${summary} ${plan} ${toString cfg.notifications.intervalDays}";
      };
    };
  };
}
