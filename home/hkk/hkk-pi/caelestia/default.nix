{
  imports = [
    ./cards.nix
    ./containers.nix
  ];

  programs.caelestia = {
    # Use Vulkan instead of OpenGL
    systemd.environment = [ "QSG_RHI_BACKEND=vulkan" ];

    settings = {
      appearance = {
        anim.durations.scale = 0.5;
        deformScale          = 0;
      };

      bar.workspaces.activeTrail = false;
    };

    extraPluginPatches = [
      ../../../../patches/hkk-pi/caelestia/performance.patch
    ];
  };
}