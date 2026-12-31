# Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix

    ./admin-password.nix
    ./audio.nix
    ./bluetooth.nix
    ./coolercontrol.nix
    ./disko.nix
    ./game-mode.nix
    ./gamepads.nix
    ./gpu-screen-recorder.nix
    ./kernel.nix
    ./login-display.nix
    ./pam.nix
    ./peripherals.nix
    ./power.nix
    ./ramdisk.nix
    ./rescue.nix
    ./secure-boot.nix
    ./sops.nix
    ./storage.nix
    ./ssh.nix
    ./swap.nix
    ./udev.nix
    ./udisks.nix
    ./virtualisation.nix
    ./vpn-ipsec.nix

    ./containers

    ../../modules
  ];

  networking.hostName                 = "hkk-pc";
  boot.initrd.systemd.emergencyAccess = false;
  hkk.desktop.environment             = "hyprland";

  home-manager = {
    useGlobalPkgs   = true;
    useUserPackages = true;
    users.hkk       = ../../home/hkk/hkk-pc;
    users.root      = ../../home/root;
  };

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?
}