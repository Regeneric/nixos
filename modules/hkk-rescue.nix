{ config, lib, pkgs, specialArgs, ... }:

let
  inherit (import ./storage/lib.nix { inherit config lib; }) resolveDevices;

  cfg          = config.hkk.rescue;
  luks         = config.hkk.storage.luks;
  mb           = config.boot.lanzaboote.measuredBoot;
  devices      = resolveDevices (luks.onDemandKeys.rescue or {});
  device       = if builtins.length devices == 1 then builtins.head devices else null;
  rescueConfig = specialArgs.hkkRescueConfig or null;
  keyStore     = luks.containers.rescue or null;
  disk         = config.disko.devices.disk.${device.disk};
  pki          = config.boot.lanzaboote.pkiBundle;
  marker       = "${keyStore.image}.installed";
  ready        = device != null && device.isLuks &&
                 rescueConfig != null &&
                 keyStore != null && keyStore.onDemand;

  tool = pkgs.callPackage ../packages/hkk-rescue {
    inherit rescueConfig keyStore disk;
    inherit (cfg) cleanup;

    rescuePartition = device.partition;
    pcrlockPolicy   = mb.pcrlockPolicy;
    pkiBundle       = pki;
  };
in
{
  imports = [ ../packages/hkk-rescue/notifications.nix ];

  options.hkk.rescue = {
    enable      = lib.mkEnableOption "NixOS Rescue management";
    autoInstall = lib.mkEnableOption "Automatic initial installation of NixOS Rescue";

    cleanup = {
      enable = lib.mkOption {
        type        = lib.types.bool;
        default     = true;
        description = "Automatically remove old Rescue generations during updates.";
      };

      keep = lib.mkOption {
        type        = lib.types.ints.positive;
        default     = 3;
        description = "Number of recent Rescue generations to retain.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = rescueConfig != null;
        message   = "Rescue requires a target NixOS configuration.";
      }
      {
        assertion = config.boot.lanzaboote.enable && mb.enable;
        message   = "Rescue management requires Secure Boot and Measured Boot.";
      }
      {
        assertion = device != null;
        message   = "Rescue requires exactly one partition in onDemandKeys.rescue.";
      }
      {
        assertion = device == null || device.diskExists;
        message   = "Rescue disk does not exist in Disko.";
      }
      {
        assertion = device == null || device.partitionExists;
        message   = "Rescue partition does not exist in Disko.";
      }
      {
        assertion = device == null || device.isLuks;
        message   = "Rescue requires a LUKS partition.";
      }
      {
        assertion = keyStore != null && keyStore.onDemand;
        message   = "Rescue requires an on-demand LUKS key store.";
      }
    ];

    environment.systemPackages = lib.optional ready tool;

    systemd.timers.hkk-rescue-install = lib.mkIf (cfg.autoInstall && ready) {
      description = "Schedule initial NixOS Rescue installation";
      wantedBy    = [ "timers.target" ];

      timerConfig = {
        OnBootSec   = lib.mkDefault "1min";
        AccuracySec = lib.mkDefault "10s";
      };
    };

    systemd.services.hkk-rescue-install = lib.mkIf (cfg.autoInstall && ready) {
      description = "Install NixOS Rescue";
      after = [
        "local-fs.target"
        "systemd-pcrlock-make-policy.service"
      ];

      unitConfig = {
        ConditionSecurity = "uefi-secureboot";

        ConditionPathExists = [
          "!${marker}"
          disk.device
          keyStore.image
          mb.pcrlockPolicy
          "${pki}/keys/db/db.key"
          "${pki}/keys/db/db.pem"
        ];

        ConditionPathIsMountPoint =
          lib.mkIf config.hkk.secureBoot.tpm.enable "${pki}/keys";
      };

      serviceConfig = {
        Type            = "oneshot";
        UMask           = "0077";
        TimeoutStartSec = "30min";

        ExecStart = "${lib.getExe tool} install";
      };
    };
  };
}