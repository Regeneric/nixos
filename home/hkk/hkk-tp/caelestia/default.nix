{ lib, osConfig, ... }:

let
  patchesDir = ../../../../patches/hkk-tp/caelestia;
  fprint     = osConfig.security.pam.services.caelestia-fingerprint.fprintAuth or false;
  fullCharge = osConfig.systemd.services.hkk-charge-full.enable or false;
in
{
  imports = [
    ./cards.nix
    ./containers.nix
    ./game-mode.nix
    ./instant-replay.nix
  ];

  programs.caelestia = {
    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];

    settings.bar = {
      activeWindow.compact = true;
    };

    extraShellPatches =
      lib.optional fprint (patchesDir + "/fprint-resume.patch")
      ++ lib.optional fullCharge (patchesDir + "/charge-full.patch");
  };
}