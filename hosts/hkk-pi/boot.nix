{ nixos-raspberrypi, ... }:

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

    # TBD
    plymouth.theme = "spinner";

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
