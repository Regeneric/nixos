{ config, lib, ... }:

let
  targets = [
    "hypr"
    "gtk"
    "qt"
    "terminal"

    "discord"
    "spicetify"
    "chromium"
    "btop"
    "htop"
    "nvtop"
    "fuzzel"
    "cava"
    "zed"
    "warp"
    "pandora"
  ];
in
{
  imports = [
    ./cursor.nix
    ./fonts.nix
    ./gtk.nix
    ./hyprland.nix
    ./icons.nix
    ./scheme.nix
    ./qt.nix
    ./qt5.nix
    ./terminal.nix
    ./starship.nix
    ./wallpaper.nix
  ];

  options.hkk.caelestia.theme.targets = lib.genAttrs targets (name:
    lib.mkEnableOption "Caelestia theming for ${name}"
  );

  config = lib.mkIf config.programs.caelestia.enable {
    xdg.configFile."caelestia/config.json".text =
      builtins.toJSON (removeAttrs config.hkk.caelestia [ "defaults" "templates" ]);
  };
}