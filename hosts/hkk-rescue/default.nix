{ ... }:

{
  imports = [
    ../hkk-pc/hardware-configuration.nix
    ./packages.nix
    ./recovery.nix
    ./storage.nix

    ../../packages/hkk-rescue/verify.nix

    ../../modules/boot.nix
    ../../modules/firmware.nix
    ../../modules/locale.nix
    ../../modules/nix.nix
    ../../modules/ntp.nix
    ../../modules/secure-boot.nix
  ];

  networking.hostName                  = "hkk-rescue";

  boot.initrd.systemd.emergencyAccess  = false;
  boot.loader.efi.canTouchEfiVariables = false;
  boot.lanzaboote.measuredBoot.enable  = false;

  services.getty.autologinUser         = "root";

  hardware.enableAllFirmware           = false;
  services.fwupd.enable                = false;
  nix.optimise.automatic               = false;

  system.stateVersion = "26.11";
}