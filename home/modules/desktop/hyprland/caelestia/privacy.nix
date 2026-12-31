{ config, lib, pkgs, ... }:

let
  cfg    = config.programs.caelestia;
  replay = config.hkk.desktop.instantReplay.enable or false;

  apps = defaults: lib.mkOption {
    type        = lib.types.listOf lib.types.str;
    default     = defaults;
    description = "Application names or PipeWire application IDs ignored for this capture type.";
  };
in
{
  options.programs.caelestia.privacy = {
    enable = lib.mkEnableOption "privacy indicator in Caelestia" // { default = true; };

    ignore = {
      microphone = apps [ "discord" "vesktop" "hkk-replay" ];
      camera     = apps [];
      screen     = apps [ "hkk-replay" ];
    };
  };

  config = lib.mkIf (cfg.enable && cfg.privacy.enable) {
    systemd.user.services = lib.mkIf replay {
      hkk-replay.Service.Environment = [ "PULSE_PROP=application.id=hkk-replay" ];
    };

    programs.caelestia.extraShellPatches = [
      (pkgs.replaceVars ../../../../../patches/caelestia/privacy.patch {
        replay = if replay then "Replay.online && !!Replay.state.ready" else "false";
        ignore = builtins.toJSON (lib.mapAttrs (_: map lib.toLower) cfg.privacy.ignore);
      })
    ];
  };
}