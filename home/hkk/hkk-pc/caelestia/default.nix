{
  imports = [
    ./caps-lock-dot.nix
    ./cards.nix
    ./containers.nix
    ./drawer.nix
    ./game-mode.nix
    ./instant-replay.nix
    ./notifications.nix
    ./peripherals.nix
    ./sidebar.nix
  ];

  programs.caelestia = {
    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];
  };
}