{ config, lib, pkgs, ... }:

let
  cfg    = config.hardware.battery.chargeThresholds;
  helper = "${python}/bin/python3 ${./power.py}";
  restore = "${helper} restore ${toString cfg.start} ${toString cfg.stop}";

  batteryConditions = [
    "/sys/class/power_supply/BAT*/charge_control_start_threshold"
    "/sys/class/power_supply/BAT*/charge_control_end_threshold"
  ];

  plasmaIntegration =
    cfg.enable
    && cfg.stop < 100
    && config.services.upower.enable
    && config.services.desktopManager.plasma6.enable;

  python = pkgs.python3.withPackages (ps: [
    ps.dbus-next
  ]);
in
{
  options.hardware.battery.chargeThresholds = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Enable battery charge thresholds.";
    };

    start = lib.mkOption {
      type        = lib.types.ints.between 0 99;
      default     = 75;
      description = "Battery percentage below which charging starts.";
    };

    stop = lib.mkOption {
      type        = lib.types.ints.between 1 100;
      default     = 80;
      description = "Battery percentage at which charging stops.";
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = !cfg.enable || cfg.start < cfg.stop;
          message   = "Battery charge start threshold must be lower than stop threshold.";
        }
      ];

      powerManagement.enable                = lib.mkDefault true;
      services.power-profiles-daemon.enable = lib.mkDefault true;

      services.upower = {
        enable                 = lib.mkDefault true;
        usePercentageForPolicy = lib.mkDefault true;
        percentageLow          = lib.mkDefault 20;
        percentageCritical     = lib.mkDefault 10;
        percentageAction       = lib.mkDefault 5;
        criticalPowerAction    = lib.mkDefault (
          if config.swapFile.enable then "Hibernate" else "PowerOff"
        );
      };

      systemd.services.hkk-charge-thresholds = lib.mkIf cfg.enable {
        description = "Apply battery charge thresholds";

        wantedBy = [ "multi-user.target" ];

        after = [
          "systemd-modules-load.service"
          "upower.service"
        ];

        before = [
          "display-manager.service"
          "hkk-charge-full.service"
        ];

        unitConfig = {
          ConditionPathExistsGlob = batteryConditions;
          ConditionPathExists     = "!/run/hkk-charge-full";
        };

        serviceConfig = {
          Type             = "oneshot";
          RemainAfterExit  = true;
          RuntimeDirectory = "hkk-charge-thresholds";
          ExecStart        = restore;

          NoNewPrivileges = true;
          PrivateTmp      = true;
          ProtectHome     = true;
          ProtectSystem   = "full";
        };
      };
    }

    (lib.mkIf plasmaIntegration {
      nixpkgs.overlays = [
        (_: prev: {
          kdePackages = prev.kdePackages.overrideScope (_: kde: {
            powerdevil = kde.powerdevil.overrideAttrs (old: {
              patches = (old.patches or []) ++ [
                ../../patches/powerdevil.patch
              ];
            });
          });
        })
      ];

      security.polkit.extraConfig = builtins.readFile ./power.js;

      systemd.services.hkk-charge-full = {
        description = "Temporarily charge the battery to 100%";

        wants = [ "upower.service" ];
        after = [ "upower.service" ];

        unitConfig.ConditionPathExistsGlob = "/sys/class/power_supply/BAT*/charge_control_end_threshold";

        serviceConfig = {
          Type                 = "simple";
          RuntimeDirectory     = "hkk-charge-full";
          RuntimeDirectoryMode = "0755";
          ExecStart            = "${helper} full";
          ExecStopPost         = "${helper} restore ${toString cfg.start} ${toString cfg.stop}";
          Restart              = "no";
          NoNewPrivileges      = true;
          PrivateTmp           = true;
          ProtectHome          = true;
          ProtectSystem        = "full";
        };
      };
    })
  ];
}
