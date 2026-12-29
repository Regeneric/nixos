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
      autoLoad = true;
    };

    wayland.windowManager.hyprland.settings = lib.mkIf enabled {
      scheme._var = lib.generators.mkLuaInline ''require("caelestia.scheme")'';

      config = {
        general.col = {
          active_border   = rgba "primary" "e6";
          inactive_border = rgba "onSurfaceVariant" "11";
        };

        group = {
          col = {
            border_active          = rgba "primary" "e6";
            border_inactive        = rgba "onSurfaceVariant" "11";
            border_locked_active   = rgba "primary" "e6";
            border_locked_inactive = rgba "onSurfaceVariant" "11";
          };

          groupbar = {
            font_family               = lib.mkDefault (builtins.head config.fonts.fontconfig.defaultFonts.monospace);
            font_size                 = lib.mkDefault 15;
            gradients                 = lib.mkDefault true;
            gradient_round_only_edges = lib.mkDefault false;
            gradient_rounding         = lib.mkDefault 5;
            height                    = lib.mkDefault 25;
            indicator_height          = lib.mkDefault 0;
            gaps_in                   = lib.mkDefault 3;
            gaps_out                  = lib.mkDefault 3;
            text_color                = rgba "onPrimary" "ff";

            col = {
              active          = rgba "primary" "d4";
              inactive        = rgba "outline" "d4";
              locked_active   = rgba "primary" "d4";
              locked_inactive = rgba "secondary" "d4";
            };
          };
        };

        decoration.shadow.color = rgba "inversePrimary" "10";
      };
    };

    systemd.user.services.caelestia-init.Service.ExecStartPost =
      lib.mkIf (cfg.systemd.enable && cfg.cli.enable && enabled)
        "-${osConfig.programs.hyprland.package}/bin/hyprctl reload";
  };
}