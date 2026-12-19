{ config, lib, pkgs, ... }:

let
  boot    = config.boot.lanzaboote;
  migrate = pkgs.callPackage ../../../packages/hkk-secrets-migrate {
    systemd = config.systemd.package;
    inherit (boot) pkiBundle;
    inherit (boot.measuredBoot) pcrlockPolicy pcrlockDirectory pcrs;
  };
in
{
  options.hkk.secureBoot.tpm.enable =
    lib.mkEnableOption "TPM protection for the Secure Boot signing keys";

  config = {
    environment.systemPackages = [ migrate ];

    # Keep sbctl's writable databases and GUID outside the read-only key store.
    hkk.storage.luks.containers.secureboot = lib.mkIf config.hkk.secureBoot.tpm.enable {
      image      = "/nix/var/secrets/secureboot.luks";
      mountpoint = "${boot.pkiBundle}/keys";
    };
  };
}
