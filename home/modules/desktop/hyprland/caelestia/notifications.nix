{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia.notifications;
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
  };

  config = lib.mkIf (config.programs.caelestia.enable && cfg.blockedApps != []) {
    programs.caelestia.extraShellPatches = [
      (pkgs.replaceVars ../../../../../patches/caelestia/notification-filter.patch {
        blockedApps = builtins.toJSON (map lib.toLower cfg.blockedApps);
      })
    ];
  };
}