{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = config.hkk.caelestia.theme.targets.gtk;
  cli     = lib.getExe cfg.cli.package;

  applyGtk = pkgs.writeShellScript "caelestia-gtk" ''
    set -e

    for file in "${config.xdg.configHome}"/gtk-{3,4}.0/gtk.css; do
      if ! ${pkgs.gnugrep}/bin/grep -Fsxq '@import "thunar.css";' "$file"; then
        name=$(${cli} scheme get --name)
        exec ${cli} scheme set --name "$name"
      fi
    done
  '';
in
{
  config = lib.mkIf cfg.enable {
    hkk.caelestia.theme.targets.gtk = lib.mkDefault true;

    home.packages = lib.mkIf enabled [
      pkgs.adw-gtk3
    ];

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable && cfg.cli.enable) [ "-${applyGtk}" ];
  };
}