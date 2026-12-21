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
  };
}