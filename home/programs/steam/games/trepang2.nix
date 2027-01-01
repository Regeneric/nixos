{ lib, ... }:

{
  imports = [
    ../gamescope.nix
    # ../environment.nix
    ../mangohud.nix
  ];

  appId  = 1164940;
  name   = lib.mkDefault "Trepang2";
  proton = lib.mkDefault "GE-Proton";

  arguments     = lib.mkDefault [];
  feralGameMode = lib.mkDefault true;

  hyprland = {
    fullscreen = lib.mkDefault true;
    workspace  = lib.mkDefault 5;
    monitor    = lib.mkDefault "DP-1";
  };

  caelestia = {
    gameMode = lib.mkDefault true;
    dnd      = lib.mkDefault null;    # true / false / null
    replay   = lib.mkDefault null;    # true / false / null
  };
}