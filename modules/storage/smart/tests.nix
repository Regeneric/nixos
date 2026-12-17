{ config, lib, pkgs, ... }:

let
  cfg = config.services.smartd.tests;
  inherit (lib) mkOption types;

  runner = pkgs.writeShellApplication {
    name = "hkk-smart-tests";
    runtimeInputs = [
      config.systemd.package
      pkgs.coreutils
      pkgs.gnused
      pkgs.jq
      pkgs.libnotify
      pkgs.smartmontools
    ];
    text = builtins.readFile ./tests.sh;
  };

  testOptions = schedule: {
    enable = mkOption {
      type = types.bool;
      default = true;
    };

    schedule = mkOption {
      type = types.str;
      default = schedule;
    };
  };

  tests = lib.filterAttrs (name: _: cfg.${name}.enable) {
    short    = { flag = "short"; label = "short"; };
    extended = { flag = "long";  label = "extended"; };
  };

  unitName = name: "hkk-smart-${name}";
  units = makeUnit: lib.mapAttrs' (name: test: lib.nameValuePair (unitName name) (makeUnit name test)) tests;

  graphicalUnit = {
    partOf = [ "graphical-session.target" ];
    unitConfig.ConditionUser = map (user: "|${user}") cfg.users;
  };

  acCondition = lib.optionalAttrs cfg.acPowerOnly { ConditionACPower = true; };

  # Device paths use the restricted character set declared below.
  exec = args: lib.concatStringsSep " " ([ (lib.getExe runner) ] ++ args ++ cfg.devices);
in
{
  options.services.smartd.tests = {
    enable = mkOption {
      type    = types.bool;
      default = config.services.smartd.enable;
    };

    confirmation = mkOption {
      type    = types.bool;
      default = true;
    };

    timeout = mkOption {
      type    = types.ints.positive;
      default = 120;
    };

    acPowerOnly = mkOption {
      type    = types.bool;
      default = false;
    };

    devices = mkOption {
      type        = types.nonEmptyListOf (types.strMatching "/dev/[a-zA-Z0-9_./:+-]+");
      default     = lib.unique (map (disk: disk.device) (lib.attrValues config.disko.devices.disk));
      description = "Devices selected for SMART self-tests. Defaults to all disks declared in Disko.";
    };

    users = mkOption {
      type        = types.nonEmptyListOf types.str;
      default     = [ "hkk" ];
      description = "Users who receives SMART self-test prompts and may start scheduled tests.";
    };

    short    = testOptions "Sat *-*-* 12:00:00";
    extended = testOptions "*-*-01 14:00:00";
  };

  config = lib.mkIf (cfg.enable && tests != {}) {
    systemd.user.timers = units (name: _: graphicalUnit // {
      wantedBy = [ "graphical-session.target" ];

      timerConfig = {
        OnCalendar = cfg.${name}.schedule;
        Persistent = true;
      };
    });

    systemd.user.services = units (name: test: graphicalUnit // {
      description = "Request SMART ${name} self-test";
      after       = [ "graphical-session.target" ];
      unitConfig  = graphicalUnit.unitConfig // acCondition;

      serviceConfig = {
        Type = "oneshot";
        ExecStart = exec [
          "prompt"
          "${unitName name}.service"
          test.label
          (lib.boolToString cfg.confirmation)
          (toString cfg.timeout)
        ];
      };
    });

    systemd.services = units (name: test: {
      description = "Start SMART ${name} self-test";
      unitConfig  = acCondition;

      serviceConfig = {
        Type = "oneshot";
        ExecStart = exec [ "run" test.flag ];
      };
    });

    security.polkit.enable = true;

    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        var users = ${builtins.toJSON cfg.users};
        var units = ${builtins.toJSON (
          map (name: "${unitName name}.service") (builtins.attrNames tests)
        )};

        if (users.indexOf(subject.user) !== -1 &&
            action.id === "org.freedesktop.systemd1.manage-units" &&
            action.lookup("verb") === "start" &&
            units.indexOf(action.lookup("unit")) !== -1) {
          return polkit.Result.YES;
        }
      });
    '';
  };
}
