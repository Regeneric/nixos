{ lib, ... }:

{
  imports = [
    ./dns.nix

    ./acme
    ./firewall
    ../../containers
    ./vpn-ipsec
  ];

  networking.networkmanager.enable = lib.mkDefault true;

  # networking.wireless.enable = true;    # Enables wireless support via wpa_supplicant.
}