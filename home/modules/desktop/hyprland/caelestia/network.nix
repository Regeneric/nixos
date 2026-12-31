{ config, lib, pkgs, ... }:

let
  helper = pkgs.writeShellScript "caelestia-network" ''
    exec ${pkgs.python3}/bin/python3 -sB ${./network.py} "$@"
  '';
in
{
  programs.caelestia.extraShellPatches = lib.mkIf config.programs.caelestia.enable [
    (pkgs.replaceVars ../../../../../patches/caelestia/network.patch { inherit helper; })
  ];
}
