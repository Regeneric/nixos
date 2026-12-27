{ lib, ... }:

{
  imports = [
    ./dns.nix
  
    ./acme
    ./firewall
    ./pihole
    ./searxng
    ./vpn-ipsec
  ];

  networking.networkmanager.enable = lib.mkDefault true;

  # networking.wireless.enable = true;    # Enables wireless support via wpa_supplicant.
}
