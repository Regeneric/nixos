{ lib, ... }:

{
  imports = [
    ../mangohud.nix
    ../gamescope.nix
  ];

  appId  = 1684350;
  name   = lib.mkDefault "The Thaumaturge";
  proton = lib.mkDefault "GE-Proton";

  # Skip launcher
  launchOptions = lib.mkDefault "";

  arguments   = lib.mkDefault [];
  environment = lib.mkDefault {
    # PROTON_LOG = "1";
    # DXVK_LOG_LEVEL = "warn";
  };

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