{ config, lib, options, pkgs, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  config = lib.mkIf hypr.enable {
    services.xwayclip.enable = lib.mkDefault true;

    wayland.windowManager.hyprland.systemd.extraCommands =
      options.wayland.windowManager.hyprland.systemd.extraCommands.default
      ++ [ "${pkgs.spice-vdagent}/bin/spice-vdagent" ];
  };
}