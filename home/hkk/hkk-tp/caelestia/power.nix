{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;
in
{
  config = lib.mkIf (cfg.enable && cfg.systemd.enable) {
    systemd.user.services.caelestia.Service.ExecStart = lib.mkForce (
      lib.concatStringsSep " " [
        "${pkgs.systemd}/bin/systemd-inhibit"
        "--what=handle-power-key"
        "--who=Caelestia"
        "--mode=block"
        "${cfg.package}/bin/caelestia-shell"
      ]
    );

    wayland.windowManager.hyprland.settings.bind = [
      {
        # Power button
        _args = [
          "XF86PowerOff"
          (lib.generators.mkLuaInline ''hl.dsp.global("caelestia:session")'')
        ];
      }
    ];
  };
}