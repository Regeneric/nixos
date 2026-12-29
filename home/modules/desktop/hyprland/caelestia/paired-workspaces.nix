{ config, lib, pkgs, ... }:

let
  count = config.hkk.hyprland.workspacePairCount;
in
{
  config.programs.caelestia = lib.mkIf (config.programs.caelestia.enable && count > 0) {
    extraShellPatches = [
      (pkgs.replaceVars ../../../../../patches/caelestia/paired-workspaces.patch {
        pairCount = toString count;
      })
    ];
  };
}