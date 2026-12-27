{ config, lib, osConfig, ... }:

let
  cfg  = config.programs.caelestia;
  hypr = config.wayland.windowManager.hyprland;

  enabled = config.hkk.caelestia.theme.targets.hypr;

  rgba = name: alpha: lib.mkDefault (lib.generators.mkLuaInline
    ''"rgba(" .. scheme.${name} .. "${alpha})"''
  );
in
{
  config = lib.mkIf (hypr.enable && cfg.enable) {
    hkk.caelestia.theme.targets.hypr = lib.mkDefault true;

    wayland.windowManager.hyprland.extraLuaFiles."caelestia.scheme" = lib.mkIf enabled {
      content  = ./scheme.lua;
      autoLoad = false;
    };

    wayland.windowManager.hyprland.settings = lib.mkIf enabled {
      scheme._var = lib.generators.mkLuaInline ''require("caelestia.scheme")'';

      config = {
        general.col = {
          active_border   = rgba "primary" "e6";
          inactive_border = rgba "onSurfaceVariant" "11";
        };

        decoration.shadow.color = rgba "inversePrimary" "10";
      };
    };

    systemd.user.services.caelestia-init.Service.ExecStartPost =
      lib.mkIf (cfg.systemd.enable && cfg.cli.enable && enabled)
        "-${osConfig.programs.hyprland.package}/bin/hyprctl reload";
  };
}