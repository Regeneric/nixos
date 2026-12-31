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
    clipboard.privateMode = {
      enable  = true;
      timeout = 15; # Minutes, 0 means until stopped or logged out
    };

    system = {
      dashboard     = true;
      notifications = true;
    };

    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];
  };
}
