{
  imports = [
    ../modules/git.nix
    ../modules/places.nix
    ../modules/trash.nix
    ../modules/xdg.nix

    ../modules/desktop
    ../modules/dolphin
    ../modules/terminal
  ];

  home.stateVersion = "26.11";
}