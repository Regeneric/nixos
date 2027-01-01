{ lib, ... }:

{
  imports = [
    ../gamescope.nix
    # ../environment.nix
    ../mangohud.nix
  ];

  appId  = 1086940;
  name   = lib.mkDefault "Baldur's Gate 3";
  proton = lib.mkDefault "GE-Proton";

  arguments = lib.mkDefault [
    "--skip-launcher"
    "--dx11"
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