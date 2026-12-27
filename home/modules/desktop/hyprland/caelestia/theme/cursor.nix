{ config, lib, pkgs, ... }:

let
  cursor = config.home.pointerCursor;

  sweet = pkgs.linkFarm "sweet-cursors" {
    "share/icons/Sweet-cursors" = "${pkgs.sweet-nova}/share/icons/Sweet-cursors";
  };
in
{
  config = lib.mkIf config.programs.caelestia.enable {
    home.pointerCursor = {
      enable  = lib.mkDefault true;
      package = lib.mkDefault sweet;
      name    = lib.mkDefault "Sweet-cursors";
      size    = lib.mkDefault 24;

      x11.enable      = lib.mkDefault true;
      dotIcons.enable = lib.mkDefault false;
    };

    wayland.windowManager.hyprland.settings.config.cursor.enable_hyprcursor =
      lib.mkDefault cursor.hyprcursor.enable;

    dconf.settings."org/gnome/desktop/interface" = {
      cursor-theme = lib.mkDefault cursor.name;
      cursor-size  = lib.mkDefault cursor.size;
    };
  };
}