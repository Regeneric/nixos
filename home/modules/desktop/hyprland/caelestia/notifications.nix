{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia.notifications;
  focus = cfg.focus;
  patches = ../../../../../patches/caelestia;
in
{
  options.programs.caelestia.notifications = {
    blockedApps = lib.mkOption {
      type        = lib.types.listOf lib.types.str;
      default     = [];
      description = "Discard notifications by application name or desktop entry.";
    };

    screenshots = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Notify after screenshots taken.";
    };

    focus = {
      enable = lib.mkEnableOption "Focus mode in Caelestia";

      defaultDuration = lib.mkOption {
        type = lib.types.ints.positive;
        default = 30;
        description = "Initially selected focus duration in minutes.";
      };

      durations = lib.mkOption {
        type = lib.types.nonEmptyListOf lib.types.ints.positive;
        default = [ 15 30 60 120 ];
        description = "Available focus durations in minutes.";
      };

      hiddenApps = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Hide applications and notification senders in the Focus mode picker.";
      };

      defaultMutedApps = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Preselected applications or notification senders.";
      };
    };
  };

  config = lib.mkIf config.programs.caelestia.enable {
    assertions = [{
      assertion = !focus.enable || builtins.elem focus.defaultDuration focus.durations;
      message = "Caelestia focus.defaultDuration must be in focus.durations.";
    }];

    programs.caelestia.extraShellPatches = lib.mkMerge [
      (lib.mkIf (cfg.blockedApps != [] || focus.enable) [
        (pkgs.replaceVars (patches + "/notification-filter.patch") {
          blockedApps = builtins.toJSON (map lib.toLower cfg.blockedApps);
        })
      ])
      (lib.mkIf focus.enable (lib.mkOrder 1800 [
        (pkgs.replaceVars (patches + "/focus.patch") {
          focusConfig = builtins.toJSON {
            inherit (focus) defaultDuration defaultMutedApps hiddenApps;
            durations = lib.unique focus.durations;
          };
        })
      ]))
    ];
  };
}
