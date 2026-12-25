{ lib, ... }:

{
  imports = [
    ./brave.nix
    ./dolphin.nix
    ./foot.nix
    ./git.nix
    ./konsole.nix
    ./steam.nix
    ./thunar.nix

    ../../home/programs
  ];
}
