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
    ./plasma.nix
    ./ramdisk.nix
    ./secure-boot.nix
    ./sops.nix
    ./users.nix
    ./virtualisation.nix

    ./networking
    ./pam
    ./plymouth
    ./power
    ./programs
    ./ssh
    ./storage
  ];
}
