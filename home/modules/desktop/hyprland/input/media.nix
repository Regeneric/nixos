{ config, lib, pkgs, ... }:

let
  hypr = config.wayland.windowManager.hyprland;

  audio = key: command: repeating: {
    _args = [
      key
      (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("${pkgs.wireplumber}/bin/wpctl ${command}")'')
      { locked = true; inherit repeating; }
    ];
  };
in
{
  wayland.windowManager.hyprland.settings.bind = lib.mkIf hypr.enable [
    (audio "XF86AudioMute"        "set-mute @DEFAULT_AUDIO_SINK@ toggle"       false)
    (audio "XF86AudioLowerVolume" "set-volume @DEFAULT_AUDIO_SINK@ 5%-"        true)
    (audio "XF86AudioMicMute"     "set-mute @DEFAULT_AUDIO_SOURCE@ toggle"     false)
    (audio "XF86AudioRaiseVolume" "set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+" true)
  ];
}