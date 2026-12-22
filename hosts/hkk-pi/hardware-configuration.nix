{ lib, nixos-raspberrypi, ... }:

{
  imports = with nixos-raspberrypi.nixosModules; [
    nixos-raspberrypi.lib.inject-overlays

    raspberry-pi-5.base
    raspberry-pi-5.display-vc4
    raspberry-pi-5.bluetooth
    raspberry-pi-5.wireless
  ];

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";

  hardware.raspberry-pi = {
    bluetooth.enable                 = true;
    wireless.brcmfmac-options.enable = true;

    config.all = {
      base-dt-params = {
        i2c_arm = { enable = true; value = "on"; };
        spi     = { enable = true; value = "on"; };
        audio   = { enable = true; value = "on"; };
        krnbt   = { enable = true; value = "on"; };
      };

      dt-overlays = {
        vc4-kms-v3d = { enable = true; };
      };
      
      options = {
        arm_64bit            = { enable = true; value = true; };
        arm_boost            = { enable = true; value = true; };
        avoid_warnings       = { enable = true; value = true; };
        camera_auto_detect   = { enable = true; value = true; };
        disable_fw_kms_setup = { enable = true; value = true; };
        disable_overscan     = { enable = true; value = true; };
        display_auto_detect  = { enable = true; value = true; };
        enable_uart          = { enable = true; value = true; };
        kernel               = { enable = true; value = "kernel.img"; };
        max_framebuffers     = { enable = true; value = 2; };
        os_prefix            = { enable = true; value = "nixos/default/"; };
      };
    };

    extra-config = lib.mkForce ''
      [all]
      initramfs initrd followkernel
    '';
  };

  hardware.i2c.enable = true;
}
