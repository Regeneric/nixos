{ config, lib, pkgs, utils, ... }:

let
  inherit (lib) types;
  inherit (import ../lib.nix { inherit config lib; }) resolveDevices;

  cfg          = config.hkk.storage.luks.autoUnlock;
  devices      = resolveDevices cfg.devices;
  manualOnly   = resolveDevices cfg.manualOnly;
  luksDevices  = lib.filter (device: device.isLuks) devices;
  partitionIds = map (device: device.id) devices;
  mapperNames  = map (device: device.luks.name) luksDevices;
  keyDirectory = "/nix/var/secrets/disks";

  prompt        = config.hkk.storage.luks.prompt;
  promptDevices = lib.optionals prompt.enable (lib.concatMap (g:
    map (d: d // { inherit (g) unlessExists; }) (resolveDevices g.devices)
  ) (lib.filter (g: g.enable) (lib.attrValues prompt.groups)));

  promptsFor = d: lib.filter (p:
    p.isLuks && p.luks.name == d.name
  ) promptDevices;

  promptChecks = d:
    let
      marker = if cfg.tpm then config.hkk.storage.luks.containers.disks.image else d.keyFile;
    in
    map (p: {
      assertion = p.id == d.id && p.unlessExists == marker;
      message = "LUKS: prompt for '${d.name}' must target '${d.id}' with unlessExists = '${marker}'.";
    }) (promptsFor d);


  unlockDevices = map (device: device // {
    name          = device.luks.name;
    device        = device.luks.device;
    keyFile       = "${keyDirectory}/${device.luks.name}.key";
    allowDiscards = device.luks.settings.allowDiscards or false;
  }) luksDevices;

  requiredFilesystems = lib.filter (fs:
    utils.fsNeededForBoot fs      ||
    fs.mountPoint == keyDirectory ||
    lib.hasPrefix "${lib.removeSuffix "/" fs.mountPoint}/" keyDirectory
  ) (lib.attrValues config.fileSystems);

  partitionAssertions = device: [
    {
      assertion = device.diskExists;
      message   = "LUKS autoUnlock: Disko disk '${device.disk}' does not exist.";
    }
    {
      assertion = !device.diskExists || device.partitionExists;
      message   = "LUKS autoUnlock: partition '${device.id}' does not exist.";
    }
    {
      assertion = !device.partitionExists || device.isLuks;
      message   = "LUKS autoUnlock: partition '${device.id}' is not LUKS.";
    }
  ];

  deviceAssertions = device: [
    {
      assertion = !device.isLuks || !device.luks.initrdUnlock;
      message   = "LUKS autoUnlock: partition '${device.id}' requires initrdUnlock = false.";
    }
    {
      assertion = !device.isLuks || !(lib.any (fs: fs.device == "/dev/mapper/${device.luks.name}") requiredFilesystems);
      message   = "LUKS autoUnlock: partition '${device.id}' is required for boot or key store access.";
    }
    {
      assertion = !(lib.elem device.partition (cfg.manualOnly.${device.disk} or []));
      message   = "LUKS autoUnlock: partition '${device.id}' is restricted to manual unlocking.";
    }
  ];
in
{
  options.hkk.storage.luks.onDemandKeys = lib.mkOption {
    type        = types.attrsOf (types.attrsOf (types.nonEmptyListOf types.str));
    default     = {};
    description = "Manual-only partitions grouped by on-demand key store.";
  };

  options.hkk.storage.luks.autoUnlock = {
    enable = lib.mkEnableOption "Auto unlocking of additional LUKS devices";
    tpm    = lib.mkEnableOption "TPM protection for the LUKS key store";

    devices = lib.mkOption {
      type        = types.attrsOf (types.nonEmptyListOf types.str);
      default     = {};
      description = "Disko disks and their LUKS partitions to unlock automatically.";

      example = {
        intel   = [ "work" ];
        adata   = [ "storage1" ];
        sandisk = [ "storage2" ];
      };
    };

    manualOnly = lib.mkOption {
      type        = types.attrsOf (types.nonEmptyListOf types.str);
      default     = {};
      description = "LUKS partitions explicitly excluded from automatic unlocking.";
    };
  };

  config = lib.mkIf cfg.enable {
    hkk.storage.luks.containers.disks = lib.mkIf cfg.tpm {
      image      = "/nix/var/secrets/disks.luks";
      mountpoint = keyDirectory;
      optional   = true;
    };

    environment.systemPackages = lib.optional cfg.tpm (
      pkgs.callPackage ../../../packages/hkk-disk-init {
        devices = import ../../../packages/hkk-disk-init/plan.nix {
          inherit lib;
          disks   = config.disko.devices.disk;
          devices = unlockDevices;
          groups  = config.hkk.storage.mounts or {};
        };

        onDemandStores = lib.mapAttrs (name: entries:
          let
            store   = config.hkk.storage.luks.containers.${name};
            targets = resolveDevices entries;
          in
          assert lib.assertMsg (targets != [] && lib.all (d:
            lib.elem d.partition (cfg.manualOnly.${d.disk} or [])
          ) targets) "Key store '${name}' requires manualOnly partitions.";
          {
            inherit (store) image mountpoint onDemand;
            devices = import ../../../packages/hkk-disk-init/plan.nix {
              inherit lib;
              disks        = config.disko.devices.disk;
              devices      = targets;
              keyDirectory = store.mountpoint;
            };
          }
        ) config.hkk.storage.luks.onDemandKeys;

        inherit keyDirectory;
        image         = config.hkk.storage.luks.containers.disks.image;
        systemd       = config.systemd.package;
        pcrlockPolicy = config.boot.lanzaboote.measuredBoot.pcrlockPolicy;
      }
    );

    environment.etc."crypttab".text = lib.concatMapStrings (d:
      let
        opts = [
          "luks"
          "nofail"
          "headless=yes"
          "password-cache=no"
          "x-systemd.device-timeout=5s"
        ] ++ lib.optional d.allowDiscards "discard";
      in
        "${d.name} ${d.device} ${d.keyFile} ${lib.concatStringsSep "," opts}\n"
    ) unlockDevices;

    systemd.services = lib.listToAttrs (map (d:
      lib.nameValuePair "systemd-cryptsetup@${utils.escapeSystemdPath d.name}" {
        overrideStrategy = "asDropin";
        unitConfig = lib.optionalAttrs cfg.tpm {
          ConditionPathIsMountPoint = keyDirectory;
        } // lib.optionalAttrs (promptsFor d != []) {
          ConditionPathExists = "!/dev/mapper/${d.name}";
        };
      }
    ) (lib.filter (d: cfg.tpm || promptsFor d != []) unlockDevices));

    assertions = [
      {
        assertion = devices != [];
        message   = "LUKS autoUnlock requires at least one device.";
      }
      {
        assertion = lib.allUnique partitionIds;
        message   = "LUKS autoUnlock: duplicate partitions detected.";
      }
      {
        assertion = lib.allUnique mapperNames;
        message   = "LUKS autoUnlock: duplicate mapper names detected.";
      }
      {
        assertion = cfg.tpm -> (
          config.boot.lanzaboote.enable &&
          config.boot.lanzaboote.measuredBoot.enable
        );
        message   = "LUKS autoUnlock TPM protection requires Lanzaboote Measured Boot";
      }
    ]
      ++ lib.concatMap partitionAssertions (devices ++ manualOnly)
      ++ lib.concatMap deviceAssertions devices
      ++ lib.concatMap promptChecks unlockDevices;
  };
}
