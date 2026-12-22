{ lib, pkgs, nixos-raspberrypi, ... }:

{
  boot = {
    loader = {
      systemd-boot.enable      = false;
      efi.canTouchEfiVariables = false;

      raspberry-pi = {
        enable             = true;
        variant            = "5";
        bootloader         = "kernel";
        configurationLimit = 10;
      };
    };

    # Patched theme so it's centerd
    plymouth = {
      theme = "colorful_sliced";
      themePackages = lib.mkForce [
        ((pkgs.adi1090x-plymouth-themes.override {
          selected_themes = [ "colorful_sliced" ];
        }).overrideAttrs (old: {
          patches = (old.patches or []) ++ [ ../../patches/hkk-pi/plymouth/colorful_sliced.patch ];
        }))
      ];
    };

    kernelParams = [
      "plymouth.ignore-serial-consoles"
      "cfg80211.ieee80211_regdom=PL"
    ];

    initrd.kernelModules = [
      "vc4"
    ];

    # kernelPackages = pkgs.linuxPackages_rpi5;
    kernelPackages = nixos-raspberrypi.legacyPackages.aarch64-linux.linuxPackages_rpi5;
  };
}
