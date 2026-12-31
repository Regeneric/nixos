{
  imports = [
    ./caps-lock-dot.nix
    ./cards.nix
    ./clipboard.nix
    ./containers.nix
    ./drawer.nix
    ./game-mode.nix
    ./instant-replay.nix
    ./notifications.nix
    ./peripherals.nix
    ./privacy.nix
    ./sidebar.nix
  ];

  programs.caelestia = {
    system = {
      dashboard     = true;
      notifications = true;
    };

    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];
  };
}
