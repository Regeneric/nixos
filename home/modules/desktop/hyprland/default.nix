{ lib, osConfig, ... }:

{
  imports = [
    ./decorations.nix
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