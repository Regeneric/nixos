{ pkgs, ... }:

{
  boot.kernelPackages       = pkgs.linuxPackages_zen;
  boot.initrd.kernelModules = [ "xe" ];

  # Xe is newer but it's a gamble if it's better on Meteor Lake
  boot.kernelParams = [
    "i915.force_probe=!7d45"
    "xe.force_probe=7d45"
  ];
}
