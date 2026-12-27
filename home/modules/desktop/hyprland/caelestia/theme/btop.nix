{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = config.hkk.caelestia.theme.targets.btop;
  cli     = lib.getExe cfg.cli.package;

  applyBtop = pkgs.writeShellScript "caelestia-btop" ''
    set -e

    if [[ ! -s "${config.xdg.configHome}/btop/themes/caelestia.theme" ]]; then
      name=$(${cli} scheme get --name)
      exec ${cli} scheme set --name "$name"
    fi
  '';
in
{
  config = lib.mkIf (cfg.enable && config.programs.btop.enable) {
    hkk.caelestia.theme.targets.btop = lib.mkDefault true;

    programs.btop.settings = lib.mkIf enabled {
      color_theme      = lib.mkDefault "caelestia";
      theme_background = lib.mkDefault false;
      truecolor        = lib.mkDefault true;
    };

    xdg.configFile."btop/btop.conf" = lib.mkIf enabled { force = true; };

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable && cfg.cli.enable) [ "-${applyBtop}" ];
  };
}