{ config, lib, pkgs, ... }:

let
  cfg = config.boot.lanzaboote;
  mb  = cfg.measuredBoot;
  pki = cfg.pkiBundle;

  enabled = cfg.enable && mb.enable;

  agents = [
    "systemd-ask-password-console.path"
  ] ++ lib.optional config.boot.plymouth.enable
    "systemd-ask-password-plymouth.path";

  key = name: {
    privkey = "${pki}/keys/${name}/${name}.key";
    pubkey  = "${pki}/keys/${name}/${name}.pem";
    type    = "file";
  };

  tools = pkgs.callPackage ../packages/hkk-tpm {
    systemd = config.systemd.package;

    inherit (mb) pcrs pcrlockDirectory pcrlockPolicy;

    pkiBundle  = pki;
    esp        = config.boot.loader.efi.efiSysMountPoint;
    containers = config.hkk.storage.luks.containers;
  };
in
{
  imports = [ ../packages/hkk-tpm/pcrlock.nix ];

  boot.lanzaboote = {
    enable             = lib.mkDefault true;
    pkiBundle          = lib.mkDefault "/nix/var/secrets/secureboot";
    configurationLimit = lib.mkDefault (if mb.enable then 4 else 10);

    allowUnsigned           = false;
    autoGenerateKeys.enable = false;
    autoEnrollKeys.enable   = false;

    measuredBoot = {
      enable                 = lib.mkDefault true;
      pcrs                   = lib.mkDefault [ 0 1 4 7 ];
      autoCryptenroll.enable = lib.mkDefault false;
    };
  };

  boot.loader.systemd-boot.enable =
    lib.mkIf cfg.enable (lib.mkForce false);

  environment.systemPackages = [
    pkgs.sbctl
  ] ++ lib.optional enabled tools;

  environment.etc."sbctl/sbctl.conf".source =
    (pkgs.formats.yaml {}).generate "sbctl.conf" {
      keydir     = "${pki}/keys";
      guid       = "${pki}/GUID";
      files_db   = "${pki}/files.json";
      bundles_db = "${pki}/bundles.json";

      keys = {
        pk  = key "PK";
        kek = key "KEK";
        db  = key "db";
      };
    };

  systemd.services.hkk-tpm-resume = lib.mkIf enabled {
    description = "Resume pending TPM recovery";
    wantedBy    = [ "multi-user.target" ];
    wants       = agents;

    after = [
      "local-fs.target"
      "systemd-pcrlock-make-policy.service"
    ] ++ agents;

    before = [
      "display-manager.service"
      "getty@tty1.service"
    ] ++ lib.optionals config.boot.plymouth.enable [
      "plymouth-quit.service"
      "plymouth-quit-wait.service"
    ];

    unitConfig = {
      ConditionPathExists = "/etc/hkk-tpm-recovery/pending";

      RequiresMountsFor = [
        "/nix"
        "/.snapshots"
        "/home/.snapshots"
        config.boot.loader.efi.efiSysMountPoint
      ];
    };

    serviceConfig = {
      Type            = "oneshot";
      ExecStart       = "${tools}/bin/hkk-tpm-recover --resume";
      TimeoutStartSec = "10min";
      Restart         = "no";
      UMask           = "0077";
    };
  };

  system.build.hkkTpmRecovery = lib.mkIf enabled (
    pkgs.symlinkJoin {
      name  = "hkk-tpm-recovery";
      paths = [
        tools
        config.systemd.units."hkk-tpm-resume.service".unit
      ];
    }
  );
}
