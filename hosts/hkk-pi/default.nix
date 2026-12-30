{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./admin-password.nix
    ./boot.nix
    ./disko.nix
    ./ntp.nix
    ./packages.nix
    ./pam.nix
    ./power.nix
    ./secure-boot.nix
    ./sops.nix
    ./ssh.nix
    ./swap.nix
    ./udev.nix
    ./users.nix

    ./containers

    ../../modules
  ];

  networking.hostName                 = "hkk-pi";
  boot.initrd.systemd.emergencyAccess = false;
  hkk.desktop.environment             = "hyprland";    # TBC

  home-manager = {
    useGlobalPkgs   = true;
    useUserPackages = true;
    users.hkk       = ../../home/hkk/hkk-pi;
    users.root      = ../../home/root;
  };

  nix.settings = {
    extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };

  system.stateVersion = "26.11"; # Did you read the comment?
}
