{ config, lib, pkgs, ... }:

let
  widgets = config.hkk.plasma.widgets;

  advancedSeparator = pkgs.runCommand "plasma-advanced-separator-0.2.0" {
    src = builtins.fetchGit {
      url = "https://github.com/luisbocanegra/plasma-advanced-separator.git";
      ref = "refs/tags/v0.2.0";
      rev = "c4aea29296c5b82ecfbcffa6ac0c7ad7e7abc55e";
    };
  } ''
    mkdir -p $out/share/plasma/plasmoids/luisbocanegra.advanced_separator
    cp -r $src/package/. $out/share/plasma/plasmoids/luisbocanegra.advanced_separator/
  '';
in
{
  imports = [
    ./widgets/kickoff.nix
    ./widgets/quicklaunch.nix
    ./widgets/window-title.nix
    ./widgets/systemtray.nix
    ./widgets/window-buttons.nix
    ./widgets/icontasks.nix
    ./widgets/digitalclock.nix
    ./widgets/separator.nix
    ./widgets/panelcolorizer.nix
  ];

  config = lib.mkIf config.programs.plasma.enable {
    home.packages = [
      pkgs.application-title-bar
      pkgs.plasma-panel-colorizer
      advancedSeparator
    ];

    programs.plasma.panels = lib.mkDefault [
      {
        # Top Bar
        location = "top";
        alignment = "center";
        lengthMode = "fill";
        height = 32;
        floating = false;
        hiding = "normalpanel";
        opacity = "adaptive";
        screen = "all";

        widgets = [
          widgets.kickoff
          widgets.separator
          widgets.quicklaunch

          "org.kde.plasma.panelspacer"

          widgets.windowTitle

          "org.kde.plasma.panelspacer"

          widgets.systemtray
          widgets.separator
          widgets.windowButtons
          widgets.panelcolorizer.top
        ];
      }

      {
        # Bottom Dock
        location = "bottom";
        alignment = "center";
        lengthMode = "fit";
        height = 48;
        floating = true;
        hiding = "dodgewindows";
        opacity = "adaptive";
        screen = "all";

        widgets = [
          "org.kde.milou"
          widgets.icontasks
          widgets.digitalclock
        ];
      }
    ];
  };
}
