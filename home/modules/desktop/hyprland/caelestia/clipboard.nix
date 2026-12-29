{ config, lib, ... }:

let
  cfg = config.programs.caelestia;

  shortcuts = {
    "SUPER + V" = {
      action = "pick";
      label  = "Clipboard history";
    };
    "SUPER + SHIFT + V" = {
      action = "delete";
      label  = "Delete clipboard history entry";
    };
  };

  bind = key: shortcut: {
    _args = [
      key
      (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("caelestia clipboard ${shortcut.action}")'')
    ];
  };
in
{
  config = lib.mkIf (cfg.enable && cfg.cli.enable) {
    services.cliphist = {
      enable = lib.mkDefault true;
      systemdTargets = [ cfg.systemd.target ];
      extraOptions = lib.mkDefault [
        "-max-dedupe-search" "10"
        "-max-items" "50"
      ];
    };

    hkk.hyprland.shortcutLabels = lib.mkIf config.services.cliphist.enable (
      lib.mapAttrs (_: shortcut: {
        group = "Applications";
        inherit (shortcut) label;
      }) shortcuts
    );

    wayland.windowManager.hyprland.settings.bind = lib.mkIf config.services.cliphist.enable (
      lib.mapAttrsToList bind shortcuts
    );
  };
}