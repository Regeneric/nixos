{ pkgs, ... }:

{
  boot.kernelPackages           = pkgs.linuxPackages_zen;
  hardware.amdgpu.initrd.enable = true;

  boot.kernelParams = [
    "plymouth.use-simpledrm=1"
  ];
}
