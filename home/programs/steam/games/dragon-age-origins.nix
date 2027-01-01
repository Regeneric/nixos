{ lib, ... }:

{
  imports = [
    ../gamescope.nix
    # ../environment.nix
    ../mangohud.nix
  ];

  appId  = 47810;
  name   = lib.mkDefault "Dragon Age: Origins";
  proton = lib.mkDefault "GE-Proton9-27 (NixOS)";

  # Skip launcher
  launchOptions = lib.mkDefault ''
    bash -c 'shopt -s nocasematch; exec "''${@/DAOriginsLauncher.exe/bin_ship\/DAOrigins.exe}"' -- %command%
  '';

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