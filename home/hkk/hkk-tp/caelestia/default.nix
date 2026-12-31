{ lib, osConfig, pkgs, ... }:

let
  patchesDir = ../../../../patches/hkk-tp/caelestia;
  fprint     = osConfig.security.pam.services.caelestia-fingerprint.fprintAuth or false;
  fullCharge = osConfig.systemd.services.hkk-charge-full.enable or false;
in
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
    ./power.nix
    ./privacy.nix
  ];

  programs.caelestia = {
    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];

    settings.bar = {
      activeWindow.compact = true;

      statusIcons = [
        { id = "lockStatus"; enabled = true;  }
        { id = "audio";      enabled = true;  }
        { id = "microphone"; enabled = false; }
        { id = "kbLayout";   enabled = false; }
        { id = "network";    enabled = true;  }
        { id = "bluetooth";  enabled = true;  }
        { id = "battery";    enabled = true;  }
      ];
    };

    system = {
      dashboard     = true;
      notifications = true;
    };

    extraShellPatches = [
      (pkgs.replaceVars (patchesDir + "/intel-gpu.patch") {
        nvtop = lib.getExe pkgs.nvtop;
      })
    ]
      ++ lib.optional fprint (patchesDir + "/fprint-resume.patch")
      ++ lib.optional fullCharge (patchesDir + "/charge-full.patch");
  };
}
