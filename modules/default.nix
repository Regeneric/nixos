{
  imports = [
    ./audio.nix
    ./bluetooth.nix
    ./boot.nix
    ./coredump.nix
    ./firmware.nix
    ./fonts.nix
    ./hkk-rebuild.nix
    ./journald.nix
    ./locale.nix
    ./nix.nix
    ./ntp.nix
    ./packages.nix
    ./plasma.nix
    ./plymouth.nix
    ./secure-boot.nix
    ./sops.nix
    ./users.nix

    ./networking
    ./pam
    ./power
    ./programs
    ./ssh
    ./storage
  ];
}
