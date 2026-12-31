{ config, lib, pkgs, ... }:

let
  helper = pkgs.writeShellScript "caelestia-projects" ''
    export PATH=${lib.makeBinPath [ pkgs.direnv pkgs.libnotify ]}:$PATH
    exec ${pkgs.python3}/bin/python3 -IB ${./projects.py} "$@"
  '';
in
{
  programs.caelestia.extraShellPatches = lib.mkIf (
    config.programs.caelestia.enable
    && config.programs.direnv.enable
    && config.programs.vscodium.enable
  ) [
    (pkgs.replaceVars ../../../../../patches/caelestia/projects.patch {
      inherit helper;
    })
  ];
}