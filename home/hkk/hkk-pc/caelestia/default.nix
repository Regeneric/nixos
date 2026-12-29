{
  imports = [
    ./caps-lock-dot.nix
    ./cards.nix
    ./containers.nix
    ./game-mode.nix
    ./instant-replay.nix
    ./peripherals.nix
  ];

  programs.caelestia = {
    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];

    # Sidebar only on Acer monitor
    settings.bar = {
      activeWindow.compact = true;
      excludedScreens = [ "^HDMI-A-2$" ];

      statusIcons = [
        { id = "lockStatus"; enabled = true;  }
        { id = "audio";      enabled = true;  }
        { id = "microphone"; enabled = false; }
        { id = "kbLayout";   enabled = false; }
        { id = "network";    enabled = true;  }
        { id = "bluetooth";  enabled = true;  }
        { id = "battery";    enabled = true;  }
      ];

      workspaces = {
        perMonitor     = true;
        showUnoccupied = true;
        shown          = 5;
      };
    };
  };
}