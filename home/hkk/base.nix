{
  imports = [
    ../modules/git.nix
    ../modules/terminal.nix
    ../modules/trash.nix
    ../modules/xdg.nix

    ../modules/desktop
    ../modules/dolphin
  ];

  home.stateVersion = "26.11";
}
