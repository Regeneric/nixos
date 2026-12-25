{ config, lib, ... }:

let
  hypr = config.wayland.windowManager.hyprland;
in
{
  config = lib.mkIf hypr.enable {
    services.xwayclip.enable = lib.mkDefault true;

    wayland.windowManager.hyprland.settings.on = [
      {
        _args = [
          "hyprland.start"
          (lib.generators.mkLuaInline ''function() hl.exec_cmd("spice-vdagent") end'')
        ];
      }
    ];
  };
}