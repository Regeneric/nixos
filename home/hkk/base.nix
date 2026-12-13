{
  imports = [
    ../modules/git.nix
    ../modules/konsole.nix
    ../modules/kwallet.nix
    ../modules/xdg.nix

    ../modules/dolphin
    ../modules/plasma
    ../programs
  ];

  home.stateVersion = "26.11";
}
