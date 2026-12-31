{ config, lib, pkgs, ... }:

let
  hypr = config.wayland.windowManager.hyprland;

  audio = key: command: options: {
    _args = [
      key
      (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("${pkgs.wireplumber}/bin/wpctl ${command}")'')
      ({ locked = true; } // options)
    ];
  };

  volumeKeys = step: options: [
    (audio "XF86AudioLowerVolume" "set-volume @DEFAULT_AUDIO_SINK@ ${toString step}%-" options)
    (audio "XF86AudioRaiseVolume" "set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ ${toString step}%+" options)
  ];
in
{
  imports = [ (import ./volume.nix volumeKeys) ];

  wayland.windowManager.hyprland.settings.bind = lib.mkIf hypr.enable [
    (audio "XF86AudioMute"    "set-mute @DEFAULT_AUDIO_SINK@ toggle"   {})
    (audio "XF86AudioMicMute" "set-mute @DEFAULT_AUDIO_SOURCE@ toggle" {})
  ];
}
