{ config, lib, ... }:

let
  cfg = config.programs.caelestia;
  key = "SUPER + V";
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

    hkk.hyprland.shortcutLabels.${key} = lib.mkIf config.services.cliphist.enable {
      group = "Applications";
      label = "Clipboard history";
    };

    wayland.windowManager.hyprland.settings.bind = lib.mkIf config.services.cliphist.enable [
      {
        _args = [
          key
          (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("caelestia clipboard pick")'')
        ];
      }
    ];
  };
}