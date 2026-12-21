{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./admin-password.nix
    ./boot.nix
    ./disko.nix
    ./packages.nix
    ./pam.nix
    ./pihole.nix
    ./secure-boot.nix
    ./sops.nix
    ./ssh.nix
    ./swap.nix
    ./udev.nix

    ../../modules
  ];

  networking.hostName                 = "hkk-pi";
  boot.initrd.systemd.emergencyAccess = false; 

  home-manager = {
    useGlobalPkgs   = true;
    useUserPackages = true;
    users.hkk       = ../../home/hkk/hkk-pi;
    users.root      = ../../home/root;
  };

  system.stateVersion = "26.11"; # Did you read the comment?
}
