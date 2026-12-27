{
  imports = [
    ../modules/git.nix
    ../modules/places.nix
    ../modules/trash.nix
    ../modules/xdg.nix

    ../modules/desktop
    ../modules/dolphin
    ../modules/terminal
    ../modules/thunar
  ];

  home.file.".face".source = ../../assets/avatars/hkk.webp;

  home.stateVersion = "26.11";
}