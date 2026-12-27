{ config, lib, ... }:

{
  imports = [
    ./caelestia.nix
  ];

  wayland.windowManager.hyprland.settings = lib.mkIf config.wayland.windowManager.hyprland.enable {
    config.decoration = {
      blur.enabled   = false;
      glow.enabled   = false;
      shadow.enabled = false;
    };

    animation = [
      { leaf = "global"; enabled = false; }
      {
        leaf    = "workspaces";
        enabled = true;
        speed   = 1.5;
        bezier  = "default";
        style   = "fade";
      }
    ];
  };
}