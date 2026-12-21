{ config, pkgs, lib, ... }: 

{
  boot = {
    loader = {
      systemd-boot.enable      = lib.mkDefault true;
      efi.canTouchEfiVariables = lib.mkDefault true; 
    };
  
    tmp = {
      useTmpfs    = lib.mkDefault false;
      cleanOnBoot = lib.mkDefault true;
    };

    kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;    # Latest available kernel
    kernelParams   = lib.mkIf config.boot.plymouth.enable [
      "quiet"
    ];
  };
}
