{ config, lib, pkgs, ... }:

let
  theme = {
    value     = "Breeze-Dark";
    immutable = false;
  };

  css = pkgs.writeText "plasma-gtk.css" "@import 'colors.css';";
in
{
  config = lib.mkIf config.programs.plasma.enable {
    programs.plasma.configFile = {
      "gtk-3.0/settings.ini".Settings.gtk-theme-name = theme;
      "gtk-4.0/settings.ini".Settings.gtk-theme-name = theme;
    };

    dconf.settings."org/gnome/desktop/interface" = {
      gtk-theme    = theme.value;
      color-scheme = "prefer-dark";
      icon-theme   = lib.mkIf (config.programs.plasma.workspace.iconTheme != null)
        config.programs.plasma.workspace.iconTheme;
    };

    home.activation.restorePlasmaGtk = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      for file in "${config.xdg.configHome}"/gtk-{3,4}.0/gtk.css; do
        if [[ -f "$file" && ! -L "$file" ]] && grep -q '^@define-color accent_color #' "$file" \
          && grep -Fxq '@import "thunar.css";' "$file"; then
          run install -m 0644 ${css} "$file"
        fi
      done
    '';
  };
}