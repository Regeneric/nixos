{ config, lib, utils, ... }:

let
  inherit (lib) mkOption types;
  inherit (import ../lib.nix { inherit config lib; }) resolveDevices;

  luks    = config.hkk.storage.luks;
  cfg     = luks.prompt;
  systemd = config.boot.initrd.systemd.package;

  groupType = types.submodule {
    options = {
      enable        = mkOption { type = types.bool; default = true; };
      priority      = mkOption { type = types.int; default = 100; };
      tries         = mkOption { type = types.ints.positive; default = 3; };
      timeout       = mkOption { type = types.ints.unsigned; default = 0; };
      deviceTimeout = mkOption { type = types.ints.positive; default = 5; };
      passwordCache = mkOption { type = types.bool; default = false; };
      required      = mkOption { type = types.bool; default = false; };

      devices = mkOption {
        type    = types.attrsOf (types.nonEmptyListOf types.str);
        default = {};
      };

      unlessExists = mkOption {
        type = types.nullOr (types.strMatching "/[a-zA-Z0-9._+/-]+");
        default     = null;
        description = "Skip prompts when this path exists on a filesystem mounted in the initrd.";
      };
    };
  };

  groups  = lib.filter (g: g.enable) (lib.attrValues cfg.groups);
  ordered = lib.sort (a: b: a.priority < b.priority) groups;
  devices = lib.concatMap (group:
    map (d: d // { inherit group; }) (resolveDevices group.devices)
  ) ordered;
  valid = lib.filter (d: d.isLuks) devices;

  unitName = d: "hkk-luks-prompt-${utils.escapeSystemdPath d.luks.name}";
  mkPrompt = index: d:
    let
      g = d.group;
      marker = "/sysroot${g.unlessExists}";
      previous = builtins.elemAt valid (index - 1);
      opts = [
        "luks"
        "tries=${toString g.tries}"
        "timeout=${toString g.timeout}"
        "password-cache=${if g.passwordCache then "yes" else "no"}"
      ] ++ lib.optional (d.luks.settings.allowDiscards or false) "discard";

      args = utils.escapeSystemdExecArgs [
        "attach" d.luks.name d.luks.device "none" (lib.concatStringsSep "," opts)
      ];
      wait = "${systemd}/bin/udevadm wait --timeout=${toString g.deviceTimeout} ${utils.escapeSystemdExecArg d.luks.device}";
    in
    lib.nameValuePair (unitName d) {
      description = "Unlock LUKS volume ${d.luks.name}";
      wantedBy    = lib.optional (!g.required) "initrd.target";
      requiredBy  = lib.optional g.required "initrd.target";
      before      = [ "initrd.target" ];
      after       = [ "initrd-fs.target" ] ++ lib.optional (index > 0) "${unitName previous}.service";

      unitConfig = {
        DefaultDependencies = false;
        ConditionPathExists = [ "!/dev/mapper/${d.luks.name}" ]
          ++ lib.optional (g.unlessExists != null) "!${marker}";
      } // lib.optionalAttrs (g.unlessExists != null) {
        RequiresMountsFor = marker;
      };

      serviceConfig = {
        Type            = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "infinity";
        ${if g.required then "ExecStartPre" else "ExecCondition"} = wait;
        ExecStart = "${systemd}/bin/systemd-cryptsetup ${args}";
      };
    };
in
{
  options.hkk.storage.luks.prompt = {
    enable = lib.mkEnableOption "interactive LUKS unlocking in the initrd";
    groups = mkOption { type = types.attrsOf groupType; default = {}; };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.all (g: resolveDevices g.devices != []) groups;
        message = "Each enabled LUKS prompt group must contain a device.";
      }
      {
        assertion = lib.allUnique (map (d: d.id) devices) && lib.allUnique (map unitName valid);
        message = "LUKS prompt groups must use distinct partitions and mapper names.";
      }
    ] ++ map (d: {
      assertion = d.isLuks && !d.luks.initrdUnlock
        && !(lib.elem d.partition (luks.autoUnlock.manualOnly.${d.disk} or []));
      message = "LUKS prompt: '${d.id}' must be an existing LUKS partition with initrdUnlock = false and outside manualOnly.";
    }) devices;

    boot.initrd = lib.mkIf (valid != []) {
      luks.forceLuksSupportInInitrd = true;
      systemd.storePaths = [ "${systemd}/bin/udevadm" ];
      systemd.services = builtins.listToAttrs (lib.imap0 mkPrompt valid);
    };
  };
}
