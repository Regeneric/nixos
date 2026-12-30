{ pkgs, ... }:

{
  boot.kernelPackages           = pkgs.linuxPackages_zen;
  boot.kernelModules            = [ "nct6775" ];
  hardware.amdgpu.initrd.enable = true;

  boot.kernelParams = [
    "plymouth.use-simpledrm=1"
  ];
}
