{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = config.hkk.caelestia.theme.targets.qt;
  cli     = lib.getExe cfg.cli.package;

  applyQt = pkgs.writeShellScript "caelestia-qt" ''
    set -e

    dir="${config.xdg.configHome}/qtengine"

    if [[ ! -s "$dir/config.json" || ! -s "$dir/caelestia.colors" ]]; then
      name=$(${cli} scheme get --name)
      exec ${cli} scheme set --name "$name"
    fi
  '';
in
{
  config = lib.mkIf cfg.enable {
    hkk.caelestia.theme.targets.qt = lib.mkDefault true;

    qt = lib.mkIf enabled {
      enable = lib.mkDefault true;

      platformTheme = {
        name    = lib.mkDefault "qtengine";
        package = lib.mkDefault pkgs.qtengine;
      };

      style.package = lib.mkDefault pkgs.darkly;
    };

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable && cfg.cli.enable) [ "-${applyQt}" ];
  };
}