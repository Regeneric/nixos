{ config, lib, pkgs, utils, ... }:

let
  inherit (lib) types;
  inherit (import ./lib.nix { inherit config lib; }) resolveDevices;

  cfg    = config.hkk.storage.mounts;
  unlock = config.hkk.storage.luks.autoUnlock;
  prompt = config.hkk.storage.luks.prompt;
  path   = types.strMatching "/.+";

  account = types.strMatching "[a-zA-Z0-9_][a-zA-Z0-9_.-]*[$]?";
  optional = type: lib.mkOption {
    type    = types.nullOr type;
    default = null;
  };

  permissionType = types.submodule {
    options = {
      owner = optional account;
      group = optional account;
      mode  = optional (types.strMatching "[0-7]{4}");
    };
  };

  groupType = types.submodule {
    options = {
      devices = lib.mkOption {
        type = types.attrsOf (types.nonEmptyListOf types.nonEmptyStr);
      };

      mountpoint = lib.mkOption {
        type    = types.nullOr path;
        default = null;
      };

      subvolumes = lib.mkOption {
        type    = types.attrsOf types.nonEmptyStr;
        default = {};
      };

      permissions = lib.mkOption {
        type = types.attrsOf permissionType;
        default = {};
        description = "Non-recursive ownership and mode by mount target. Omitted fields are left unchanged.";
      };

      options = lib.mkOption {
        type    = types.nonEmptyListOf types.nonEmptyStr;
        default = [ "defaults" ];
      };

      fallback = lib.mkOption {
        type    = types.nullOr path;
        default = null;
        description = ''
          Directory for the entire group if any primary mount fails at boot.
          With null, declare regular NixOS filesystems without a fallback.
        '';
      };
    };
  };

  usesAutoUnlock = d:
    d.isLuks && !d.luks.initrdUnlock && unlock.enable &&
    lib.elem d.partition (unlock.devices.${d.disk} or []);

  usesPrompt = d:
    prompt.enable && lib.any (g:
      g.enable && lib.elem d.partition (g.devices.${d.disk} or [])
    ) (lib.attrValues prompt.groups);

  canUnlock = d:
    !d.isLuks || (
      !(lib.elem d.partition (unlock.manualOnly.${d.disk} or [])) &&
      (d.luks.initrdUnlock || usesAutoUnlock d || usesPrompt d)
    );

  deviceChecks = name: devices:
    lib.concatMap (d: [
      {
        assertion = d.partitionExists;
        message   = "Mounts '${name}': unknown Disko partition '${d.id}'.";
      }
      {
        assertion = canUnlock d;
        message   = "Mounts '${name}': no permitted unlock method for '${d.id}'.";
      }
    ]) devices;

  groups = lib.mapAttrs (name: group:
    let
      devices = resolveDevices group.devices;
    in
    group // {
      inherit devices;
      unit   = "hkk-mounts-${name}";
      points = if group.mountpoint != null
        then { ${group.mountpoint} = null; }
        else group.subvolumes;
      sources = lib.filter (d: d.fsType != null) devices;
      members = lib.filter (d: d.fsType == null) devices;
    }
  ) cfg;

  groupChecks = name: group:
    let
      inherit (group) devices sources;
      source = lib.head sources;

      check = assertion: message: {
        inherit assertion;
        message = "Mounts '${name}': ${message}";
      };
    in
    deviceChecks name devices ++ [
      (check (builtins.match "[A-Za-z0-9][A-Za-z0-9_.-]*" name != null)
        "Invalid group name.")
      (check ((group.mountpoint != null) != (group.subvolumes != {}))
        "Set exactly one of mountpoint or subvolumes.")
      (check (builtins.length sources == 1)
        "Exactly one partition must declare the filesystem in Disko.")
      (check (lib.allUnique (map (d: d.mountDevice) devices))
        "Duplicate devices.")
      (check (group.permissions == {} || !(lib.elem "ro" group.options))
        "Permissions require a writable mount.")
    ] ++ lib.mapAttrsToList (target: p:
      check (builtins.hasAttr target group.points &&
        (p.owner != null || p.group != null || p.mode != null))
        "Unknown mount target or empty permissions for '${target}'."
    ) group.permissions ++ lib.optionals (builtins.length sources == 1) (
      [
        (check (builtins.length devices == 1 || source.fsType == "btrfs")
          "Multiple devices require Btrfs.")
        (check (group.subvolumes == {} || source.fsType == "btrfs")
          "Subvolumes require Btrfs.")
      ] ++ lib.mapAttrsToList (target: subvol:
        check (lib.elem subvol source.subvolumes)
          "Unknown subvolume '${subvol}' for '${target}'."
      ) group.subvolumes
    );

  targets = lib.concatMap (group:
    lib.optional (group.mountpoint != null) group.mountpoint
    ++ builtins.attrNames group.subvolumes
  ) (lib.attrValues cfg);

  validPath = p:
    lib.hasPrefix "/" p &&
    lib.all (part: !(lib.elem part [ "" "." ".." ]))
      (lib.tail (lib.splitString "/" p));

  overlaps = a: b:
    lib.hasPrefix "${a}/" "${b}/" || lib.hasPrefix "${b}/" "${a}/";

  fallbackCheck = name: group: {
    assertion = group.fallback == null || (
      validPath group.fallback &&
      !(lib.any (overlaps group.fallback) targets)
    );

    message = "Mounts '${name}': invalid or overlapping fallback path.";
  };

  # Keep malformed groups out of code generation so their assertions stay readable.
  checks = name: group: groupChecks name group ++ [ (fallbackCheck name group) ];
  
  validGroups = lib.filterAttrs (name: group:
    lib.all (c: c.assertion) (checks name group)
  ) groups;
  
  static  = lib.filterAttrs (_: g: g.fallback == null) validGroups;
  dynamic = lib.filterAttrs (_: g: g.fallback != null) validGroups;

  mountOptions = group: subvol:
    group.options
    ++ map (d: "device=${d.mountDevice}") group.members
    ++ lib.optional (subvol != null) "subvol=${subvol}";

  staticMounts = _: group:
    let
      source = lib.head group.sources;
      
      # The first mount sets filesystem-wide Btrfs options. Let work precede swap.
      shared = lib.filter (g:
        lib.any (d: d.mountDevice == source.mountDevice) g.devices
      ) (lib.attrValues dynamic);
      
      timed = lib.any (lib.hasPrefix "x-systemd.device-timeout=") group.options;
    in
    lib.mapAttrs (_: subvol: {
      device  = source.mountDevice;
      fsType  = source.fsType;
      options = mountOptions group subvol
        ++ map (d: "x-systemd.requires=${d.mountDevice}") group.members
        ++ map (g: "x-systemd.after=${g.unit}.service") shared
        ++ lib.optional (lib.elem "nofail" group.options && !timed) "x-systemd.device-timeout=5s";
    }) group.points;

  # Keep staging directories flat even when one target is below another.
  slot = target:
    lib.replaceStrings [ "_" "-" "/" ] [ "__" "_h" "-" ] (lib.removePrefix "/" target);

  stage = group: target: "/run/${group.unit}/${slot target}";

  runMounts = args:
    "${pkgs.bash}/bin/bash ${./mounts.sh} ${utils.escapeSystemdExecArgs args}";

  permissionArgs = p:
    map (key: toString (p.${key} or null)) [ "owner" "group" "mode" ];

  # Static filesystems have no staging step. Follow the actual .mount unit.
  staticPermissions = _: group: lib.mapAttrs' (target: p:
    let
      id   = utils.escapeSystemdPath target;
      unit = "${id}.mount";
    in
    lib.nameValuePair "hkk-permissions-${id}" {
      description             = "Set permissions on ${target}";
      wantedBy                = [ unit ];
      unitConfig.Requisite    = unit;
      after                   = [ unit ];
      before                  = lib.optional (!(lib.elem "nofail" group.options)) "local-fs.target";
      unitConfig.DefaultDependencies = false;
      serviceConfig.Type      = "oneshot";
      path                    = [ pkgs.coreutils pkgs.util-linux ];
      serviceConfig.ExecStart = runMounts ([ "permissions" target ] ++ permissionArgs p);
    }
  ) group.permissions;

  prepareGroup = name: group:
    let
      source      = lib.head group.sources;
      rawDevices  = map (d: d.mountDevice) (lib.filter (d: !d.isLuks) group.devices);
      unlockUnits = map (d: "systemd-cryptsetup@${utils.escapeSystemdPath d.luks.name}.service")
        (lib.filter usesAutoUnlock group.devices);

      bindOptions = lib.filter (o: lib.elem o [
        "nodev" "nosuid" "noexec" "noatime" "relatime" "strictatime" "nodiratime" "ro"
      ]) group.options;

      devices = lib.concatMap (d: [
        (if d.isLuks then "--device" else "--wait-device")
        d.mountDevice
      ]) group.devices;

      points = lib.concatLists (lib.mapAttrsToList (target: subvol: [
        "--mount"
        (slot target)
        (lib.concatStringsSep "," (mountOptions group subvol))
      ] ++ permissionArgs (group.permissions.${target} or {})) group.points);
    in
    lib.nameValuePair group.unit {
      description = "Prepare filesystems for ${name}";
      
      # A missing device or a failed unlock must still allow the fallback.
      wants  = unlockUnits;
      after  = [ "local-fs-pre.target" ] ++ unlockUnits;
      before = [ "local-fs.target" ];
      
      unitConfig = {
        DefaultDependencies = false;
        RequiresMountsFor   = [ group.fallback ];
      };

      restartIfChanged = false;
      serviceConfig = {
        Type            = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "45s";
        ExecStart       = runMounts ([
          "prepare"
          "/run/${group.unit}"
          "${group.fallback}/${name}"
          source.mountDevice
          source.fsType
          (if lib.elem "ro" group.options then "-r" else "-w")
          (lib.concatStringsSep "," ([ "bind" ] ++ bindOptions))
        ] ++ devices ++ points);
      };

      path = [ pkgs.coreutils pkgs.util-linux ] ++ lib.optional (rawDevices != []) config.systemd.package;
    };

  # Expose only the completed group. Native mount units order nested targets
  # and keep late-unlocked filesystems such as /var/log out of the initrd.
  bindMounts = group: lib.mapAttrsToList (target: _: {
    what       = stage group target;
    where      = target;
    type       = "none";
    options    = "bind";
    requires   = [ "${group.unit}.service" ];
    after      = [ "${group.unit}.service" ];
    requiredBy = [ "local-fs.target" ];
    before     = [ "local-fs.target" "systemd-tmpfiles-setup.service" ]
      ++ lib.optional (target == "/var/log") "systemd-journal-flush.service";
  }) group.points;

  notifyFallback = name: group: lib.nameValuePair "${group.unit}-notify" {
    description = "Report storage fallback for ${name}";
    wantedBy = [ "graphical-session.target" ];
    unitConfig.ConditionPathExists = "/run/${group.unit}.fallback";
    serviceConfig.Type = "oneshot";
    serviceConfig.ExecStart = "${pkgs.libnotify}/bin/notify-send --urgency=critical "
      + utils.escapeSystemdExecArgs [
        "Dysk niedostępny"
        "Grupa ${name} korzysta z ${group.fallback}/${name} do następnego uruchomienia."
      ];
  };
in
{
  options.hkk.storage.mounts = lib.mkOption {
    type    = types.attrsOf groupType;
    default = {};
  };

  config = {
    assertions = lib.concatLists (lib.mapAttrsToList checks groups) ++ [
      {
        assertion = lib.allUnique targets;
        message   = "Mounts: duplicate mount points across groups.";
      }
      {
        assertion = lib.all validPath targets;
        message   = "Mounts: invalid mount path.";
      }
    ];

    fileSystems = lib.concatMapAttrs staticMounts static;
    systemd.services = lib.mapAttrs' prepareGroup dynamic
      // lib.concatMapAttrs staticPermissions static;
    systemd.mounts = lib.concatMap bindMounts (lib.attrValues dynamic);
    systemd.user.services = lib.mapAttrs' notifyFallback dynamic;

    nix.settings.build-dir = lib.mkIf (lib.elem "/var/tmp/nix-build" targets)
      (lib.mkDefault "/var/tmp/nix-build");
  };
}
