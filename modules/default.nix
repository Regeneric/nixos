{ nixvirt, ... }:

{
  imports = [
    nixvirt.nixosModules.default

    ./audio.nix
    ./bluetooth.nix
    ./boot.nix
    ./coredump.nix
    ./firmware.nix
    ./fonts.nix
    ./hkk-rebuild.nix
    ./hkk-rescue.nix
    ./hkk-restore.nix
    ./journald.nix
    ./locale.nix
    ./nix.nix
    ./ntp.nix
    ./packages.nix
    ./ramdisk.nix
    ./secure-boot.nix
    ./sops.nix
    ./users.nix
    ./virtualisation.nix

    ./desktop
    ./game-mode
    ./networking
    ./pam
    ./peripherals
    ./plymouth
    ./power
    ./programs
    ./ssh
    ./storage
  ];
}