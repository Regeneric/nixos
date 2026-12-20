{ lib, pkgs, ... }:

let
  common = import ./profiles/common.nix { inherit pkgs; };
in
{
  programs.vscodium = {
    mutableExtensionsDir = lib.mkDefault true;

    profiles.default = {
      mutableUserSettings = lib.mkDefault true;

      userSettings = lib.mapAttrs (_: lib.mkDefault) common.userSettings;
      extensions   = common.extensions;
    };
  };
}