{
  imports = [
    ../modules/git.nix
    ../modules/konsole.nix
    ../modules/xdg.nix

    ../modules/desktop
    ../modules/dolphin
  ];

  home.stateVersion = "26.11";
}
