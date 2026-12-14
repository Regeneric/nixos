{ lib, ... }:

{
  imports = [
    ./dns.nix
    ./vpn-ipsec
  ];

  networking.networkmanager.enable = lib.mkDefault true;

  # networking.wireless.enable = true;    # Enables wireless support via wpa_supplicant.
}
