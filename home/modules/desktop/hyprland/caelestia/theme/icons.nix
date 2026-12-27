{ config, lib, pkgs, ... }:

let
  cfg   = config.programs.caelestia;
  theme = config.hkk.caelestia.theme;
in
{
  options.hkk.caelestia.theme.iconTheme = lib.mkOption {
    type    = lib.types.nonEmptyStr;
    default = "Papirus-Dark";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.papirus-icon-theme ];

    programs.caelestia.systemd.environment = [
      "QS_ICON_THEME=${theme.iconTheme}"
    ];

    dconf.settings."org/gnome/desktop/interface".icon-theme =
      lib.mkIf theme.targets.gtk (lib.mkDefault theme.iconTheme);
  };
}