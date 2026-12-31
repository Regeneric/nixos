{
  imports = [
    ../base.nix

    ./hyprland/power.nix
    ./hyprland/volume.nix

    ./powerdevil.nix
    ./touchpad.nix

    ./caelestia
    ./display
    ./mouse

    ../../modules/shell
  ];
}
