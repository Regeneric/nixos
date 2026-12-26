{ config, lib, osConfig, pkgs, ... }:

let
  cfg    = config.hkk.hyprland.power.profiles;
  hypr   = config.wayland.windowManager.hyprland;
  upower = osConfig.services.upower;

  python = pkgs.python3.withPackages (ps: [
    ps.dbus-next
  ]);
in
{
  options.hkk.hyprland.power.profiles = {
    enable = lib.mkEnableOption "Automatic power profile switching";

    AC = lib.mkOption {
      type    = lib.types.enum [ "performance" "balanced" "power-saver" ];
      default = "performance";
    };

    battery = lib.mkOption {
      type    = lib.types.enum [ "performance" "balanced" "power-saver" ];
      default = "balanced";
    };

    lowBattery = lib.mkOption {
      type    = lib.types.enum [ "performance" "balanced" "power-saver" ];
      default = "power-saver";
    };
  };

  config = lib.mkIf (hypr.enable && cfg.enable) {
    assertions = [
      {
        assertion = upower.enable && osConfig.services.power-profiles-daemon.enable;
        message   = "Automatic power profiles require UPower and power-profiles-daemon.";
      }
    ];

    systemd.user.services.hkk-power-profiles = {
      Unit = {
        Description = "Automatic power profile switching";
        PartOf      = [ "hyprland-session.target" ];
        After       = [ "hyprland-session.target" ];
      };

      Service = {
        Type = "simple";

        ExecStart = lib.escapeShellArgs [
          "${python}/bin/python3"
          "${./profiles.py}"
          cfg.AC
          cfg.battery
          cfg.lowBattery
          (toString upower.percentageLow)
        ];

        Restart    = "on-failure";
        RestartSec = 5;
      };

      Install.WantedBy = [ "hyprland-session.target" ];
    };
  };
}