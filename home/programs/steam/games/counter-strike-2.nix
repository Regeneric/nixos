{ lib, ... }:

{
  imports = [
    ../gamescope.nix
    # ../environment.nix
    ../mangohud.nix
  ];

  appId         = 730;
  name          = lib.mkDefault "Counter-Strike 2";
  proton        = lib.mkDefault "native";
  nativeRuntime = lib.mkDefault "steamlinuxruntime_sniper";    # Valve's recomendation

  arguments = lib.mkDefault [
    "-vulkan"
    "-fullscreen"

    "+fps_max"    "0"
    "+fps_max_ui" "120"
  ];

  environment = {
    SDL_VIDEO_DRIVER = lib.mkDefault "wayland";
    SDL_AUDIO_DRIVER = lib.mkDefault "pipewire";
  };

  feralGameMode = lib.mkDefault true;

  mangoHud.settings = {
    fps_limit    = lib.mkOverride 900 0;
    frame_timing = lib.mkOverride 900 true;
  };

  hyprland = {
    fullscreen = lib.mkDefault true;
    workspace  = lib.mkDefault 5;
    monitor    = lib.mkDefault "DP-1";
  };

  caelestia = {
    gameMode = lib.mkDefault true;
    dnd      = lib.mkDefault true;
    replay   = lib.mkDefault true;
  };
}