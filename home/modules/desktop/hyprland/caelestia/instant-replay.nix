{ config, lib, ... }:

let
  cfg = config.hkk.desktop.instantReplay or {};
  item = label: { group = "Instant Replay"; inherit label; };
in
{
  config = lib.mkIf (config.programs.caelestia.enable && (cfg.enable or false)) {
    programs.caelestia = {
      settings.utilities.cards.recorder = lib.mkDefault true;
      extraShellPatches = [
        ../../../../../patches/caelestia/instant-replay.patch
      ];
    };

    hkk.hyprland.shortcutLabels = with cfg.shortcuts; {
      ${toggleBuffer}    = item "Toggle replay buffer";
      ${toggleRecording} = item "Start or stop recording";
    } // lib.mapAttrs (_: n: item "Save last ${toString n} seconds") save;
  };
}