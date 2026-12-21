{ lib, ... }:

{
  imports = [
    ./brave.nix
    ./git.nix
    ./konsole.nix
    ./steam.nix

    ../../home/programs
  ];
}
