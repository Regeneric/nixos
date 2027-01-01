{ lib, ... }:

{
  imports = [
    ../gamescope.nix
    # ../environment.nix
    ../mangohud.nix
  ];

  appId  = 3405340;
  name   = lib.mkDefault "Megabonk";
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