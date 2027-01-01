{ lib, ... }:

{
  imports = [
    ../mangohud.nix
    # ../environment.nix
    ../gamescope.nix
  ];

  appId  = 107410;
  name   = lib.mkDefault "Arma 3";
  proton = lib.mkDefault "GE-Proton";

  arguments = lib.mkDefault [
    "-noSplash"
    "-skipIntro"
    "-world=empty"
  ];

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