{ config, lib, ... }:

let
  inherit (lib) types;

  cfg = config.hkk.storage.luks.containers;
  mb  = config.boot.lanzaboote.measuredBoot;

  containerType = types.submodule {
    options = {
      image = lib.mkOption {
        type        = types.strMatching "/.+";
        description = "Absolute path to the LUKS2 container image.";
      };

      mountpoint = lib.mkOption {
        type        = types.strMatching "/.+";
        description = "Mount point for the decrypted container.";
      };

      optional = lib.mkOption {
        type        = types.bool;
        default     = false;
        description = "Allow boot to continue if the container is unavailable.";
      };

      onDemand = lib.mkOption {
        type        = types.bool;
        default     = false;
        description = "Open the container on demand instead of during boot.";
      };
    };
  };

  bootContainers = lib.filterAttrs (_: container: !container.onDemand) cfg;
  containers     = lib.attrValues cfg;
  images         = map (container: container.image) containers;
  mountpoints    = map (container: container.mountpoint) containers;
in
{
  options.hkk.storage.luks.containers = lib.mkOption {
    type        = types.attrsOf containerType;
    default     = {};
    description = "TPM-protected LUKS2 containers.";

    example = {
      sops-age = {
        image      = "/nix/var/secrets/age.luks";
        mountpoint = "/nix/var/secrets/age";
      };
    };
  };

  config = lib.mkIf (cfg != {}) {
    assertions = [
      {
        assertion = config.boot.lanzaboote.enable && mb.enable;
        message   = "LUKS containers require Lanzaboote Measured Boot.";
      }
      {
        assertion = lib.allUnique images;
        message   = "LUKS containers: duplicate image paths detected.";
      }
      {
        assertion = lib.allUnique mountpoints;
        message   = "LUKS containers: duplicate mount points detected.";
      }
    ];

    boot.initrd = lib.mkIf (bootContainers != {}) {
      systemd.tpm2.enable    = true;
      availableKernelModules = [ "loop" ];

      luks.devices = lib.mapAttrs (name: container: {
        device = "/sysroot${container.image}";

        crypttabExtraOpts = [
          "tpm2-device=auto"
          "tpm2-pcrlock=/sysroot${mb.pcrlockPolicy}"
          "x-initrd.attach"
          "noauto"
          "nofail"
          "password-cache=no"
        ] ++ lib.optionals container.optional [
          "headless=yes"
        ];
      }) bootContainers;
    };

    fileSystems = lib.mapAttrs' (name: container:
      lib.nameValuePair container.mountpoint {
        device        = "/dev/mapper/${name}";
        fsType        = "ext4";
        neededForBoot = true;

        options = [
          "ro"
          "nodev"
          "nosuid"
          "noexec"
        ] ++ lib.optionals container.optional [
          "nofail"
        ];
      }
    ) bootContainers;
  };
}
