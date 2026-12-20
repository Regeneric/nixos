{
  imports = [
    ../modules/git.nix
    ../modules/konsole.nix
    ../modules/xdg.nix

    ../modules/dolphin
    ../modules/plasma
  ];

  home.stateVersion = "26.11";
}
