{ lib, osConfig, ... }:

{
  imports = [
    ./polkit.nix

    ./caelestia
    ./input
    ./power
  ];

  wayland.windowManager.hyprland = {
    enable        = lib.mkDefault osConfig.programs.hyprland.enable;
    package       = null;
    portalPackage = null;
  };
}