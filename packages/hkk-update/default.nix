{ pkgs }:

pkgs.writeShellApplication {
  name = "hkk-update";

  runtimeInputs = [
    pkgs.coreutils
    pkgs.diffutils
    pkgs.git
    pkgs.jq
    pkgs.nix
    pkgs.util-linux
  ];

  text = builtins.readFile ./hkk-update.sh;
}
