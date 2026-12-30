{ lib, ... }:

{
  imports = [
    ./brave.nix
    ./dolphin.nix
    ./foot.nix
    ./git.nix
    ./gpu-screen-recorder.nix
    ./konsole.nix
    ./steam.nix
    ./thunar.nix

    ./coolercontrol

    ../../home/programs
  ];
}
