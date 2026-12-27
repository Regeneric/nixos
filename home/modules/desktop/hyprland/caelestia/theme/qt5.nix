{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = config.hkk.caelestia.templates.qt5;
  cli     = lib.getExe cfg.cli.package;

  scheme = "${config.xdg.configHome}/qt5ct/caelestia.conf";

  isQt5 = package:
    builtins.elem pkgs.libsForQt5.wrapQtAppsHook (package.nativeBuildInputs or []);

  wrapQt5 = package:
    if !isQt5 package then package else
    pkgs.symlinkJoin {
      name  = "${package.name}-qt5ct";
      paths = [ package ];
      meta  = removeAttrs (package.meta or {}) [ "outputsToInstall" ];

      nativeBuildInputs = [ pkgs.makeWrapper ];

      postBuild = ''
        for program in "$out"/bin/*; do
          [[ -f "$program" && -x "$program" ]] || continue
          wrapProgram "$program" --set QT_QPA_PLATFORMTHEME qt5ct
        done
      '';
    };

  # Qt5 QPalette::ColorRole order
  palette = text: lib.concatMapStringsSep ", " (name: "#ff{{ ${name}.hex }}") [
    text                       # WindowText
    "surfaceContainerHigh"     # Button
    "outline"                  # Light
    "outlineVariant"           # Midlight
    "surfaceContainerLowest"   # Dark
    "surfaceContainerHighest"  # Mid
    text                       # Text
    "onSurface"                # BrightText
    text                       # ButtonText
    "surfaceContainerLow"      # Base
    "surfaceContainer"         # Window
    "surfaceContainerLowest"   # Shadow
    "primary"                  # Highlight
    "onPrimary"                # HighlightedText
    "klink"                    # Link
    "kvisited"                 # LinkVisited
    "surfaceContainerHigh"     # AlternateBase
    "surface"                  # NoRole
    "surfaceContainer"         # ToolTipBase
    "onSurface"                # ToolTipText
    "outline"                  # PlaceholderText
  ];

  active = palette "onSurface";

  applyQt5 = pkgs.writeShellScript "caelestia-qt5" ''
    set -e

    if [[ ! -s "${scheme}" ]]; then
      name=$(${cli} scheme get --name)
      exec ${cli} scheme set --name "$name"
    fi
  '';
in
{
  options.hkk.caelestia.templates.qt5 =
    lib.mkEnableOption "Caelestia theming for Qt5";

  config = lib.mkIf cfg.enable {
    hkk.caelestia.templates.qt5 = lib.mkDefault true;

    home.packageTransforms = lib.mkIf enabled [ wrapQt5 ];

    home.packages = lib.mkIf enabled [
      pkgs.libsForQt5.qt5ct
    ];

    qt = lib.mkIf enabled {
      enable = lib.mkDefault true;

      qt5ctSettings = {
        Appearance = {
          style             = lib.mkDefault "Fusion";
          icon_theme        = lib.mkDefault config.hkk.caelestia.theme.iconTheme;
          custom_palette    = lib.mkDefault true;
          color_scheme_path = lib.mkDefault scheme;
        };

        Fonts = {
          general = lib.mkDefault ''"Sans Serif,12,-1,5,50,0,0,0,0,0"'';
          fixed   = lib.mkDefault ''"Monospace,12,-1,5,50,0,0,0,0,0"'';
        };
      };
    };

    xdg.configFile = lib.mkIf enabled {
      "caelestia/themes/templates.json".text = builtins.toJSON [
        {
          from = "qt5ct.conf";
          to   = scheme;
        }
      ];

      "caelestia/themes/qt5ct.conf".text = ''
        [ColorScheme]
        active_colors=${active}
        inactive_colors=${active}
        disabled_colors=${palette "outline"}
      '';
    };

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable && cfg.cli.enable) [ "-${applyQt5}" ];
  };
}