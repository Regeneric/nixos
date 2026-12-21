{ pkgs, ... }:

{
  boot.kernelPackages       = pkgs.linuxPackages_zen;
  boot.initrd.kernelModules = [ "xe" ];

  boot.kernelParams = [
    "i915.force_probe=!7d45"
    "xe.force_probe=7d45"
  ];
}
