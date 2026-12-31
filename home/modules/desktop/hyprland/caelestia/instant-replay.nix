{ config, lib, pkgs, ... }:

let
  cfg  = config.hkk.desktop.instantReplay or {};
  item = label: { group = "Instant Replay"; inherit label; };

  trim = pkgs.writeShellApplication {
    name = "trim-recording";
    runtimeInputs = with pkgs; [ coreutils util-linux ffmpeg-headless libnotify ];
    text = builtins.readFile ./trim.sh;
  };
in
{
  config = lib.mkIf (config.programs.caelestia.enable && (cfg.enable or false)) {
    programs.caelestia = {
      settings.utilities.cards.recorder = lib.mkDefault true;
      extraShellPatches = [
        ../../../../../patches/caelestia/instant-replay.patch
        (pkgs.replaceVars ../../../../../patches/caelestia/clip.patch {
          trim = lib.getExe trim;
        })
        (pkgs.replaceVars ../../../../../patches/caelestia/recordings.patch {
          busctl = lib.getExe' pkgs.systemd "busctl";
        })
      ] ++ lib.optional (cfg.compression.enable or false)
        ../../../../../patches/caelestia/compression.patch;
    };

    hkk.hyprland.shortcutLabels = with cfg.shortcuts; {
      ${toggleBuffer}    = item "Toggle replay buffer";
      ${toggleRecording} = item "Start or stop recording";
    } // lib.mapAttrs (_: n: item "Save last ${toString n} seconds") save;
  };
}