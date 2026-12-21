{ pkgs, ... }:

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

    kernelPackages = pkgs.linuxPackages_rpi5;
  };
}