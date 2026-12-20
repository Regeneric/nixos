{ lib, ... }:

{
  imports = [
    ./brave.nix
    ./git.nix
    ./konsole.nix

    ../../home/programs
  ];
}
