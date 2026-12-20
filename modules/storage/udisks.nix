{ config, lib, ... }:

let
  inherit (lib) types;
  inherit (import ./lib.nix { inherit config lib; }) resolveDevices;

  cfg           = config.hkk.storage.udisks;
  disks         = config.disko.devices.disk or {};
  containers    = config.hkk.storage.luks.containers;
  allOr         = type: types.either (types.enum [ "all" ]) type;
  diskSelection = allOr (types.attrsOf (types.listOf types.str));

  partitions = lib.mapAttrs (_: disk:
    builtins.attrNames (disk.content.partitions or {})
  ) disks;

  luks = lib.filter (d: d.isLuks) (resolveDevices partitions);

  select = selection:
    if selection == "all" then luks else resolveDevices selection;

  hiddenPartitions = select cfg.hide.luksPartitions;
  hiddenMappers    = select cfg.hide.mappers;
  hiddenContainers =
    if cfg.hide.containers == "all"
    then builtins.attrNames containers
    else cfg.hide.containers;

  hidePartition = d:
    let
      part  = disks.${d.disk}.content.partitions.${d.partition};
      match = if (part.uuid or null) != null
        then ''ENV{ID_PART_ENTRY_UUID}=="${lib.toLower part.uuid}"''
        else ''ENV{ID_PART_ENTRY_NAME}=="${part.label}"'';
    in
    ''SUBSYSTEM=="block", ENV{DEVTYPE}=="partition", ${match}, ENV{UDISKS_IGNORE}="1"'';

  hideMapper = name:
    ''SUBSYSTEM=="block", ENV{DM_NAME}=="${name}", ENV{UDISKS_IGNORE}="1"'';

  mapperLabel = d:
    ''SUBSYSTEM=="block", ENV{DM_NAME}=="${d.luks.name}", ENV{ID_FS_LABEL}=="", ENV{UDISKS_NAME}="${d.luks.name}"'';

  rules =
    map hidePartition (lib.filter (d: d.isLuks) hiddenPartitions)
    ++ map (d: hideMapper d.luks.name) (lib.filter (d: d.isLuks) hiddenMappers)
    ++ map hideMapper (lib.filter (name: builtins.hasAttr name containers) hiddenContainers)
    ++ lib.optionals cfg.useMapperNames (map mapperLabel luks);
in
{
  options.hkk.storage.udisks = {
    hide = {
      luksPartitions = lib.mkOption {
        type        = diskSelection;
        default     = {};
        description = "Encrypted Disko partitions to hide, grouped by disk, or 'all'.";
      };

      mappers = lib.mkOption {
        type        = diskSelection;
        default     = {};
        description = "Unlocked Disko mappings to hide, grouped by disk, or 'all'.";
      };

      containers = lib.mkOption {
        type        = allOr (types.listOf types.str);
        default     = [];
        description = "LUKS containers names to hide, or 'all'.";
      };
    };

    useMapperNames = lib.mkEnableOption "mapper names for unlabelled Disko LUKS volumes";
  };

  config = {
    assertions =
      map (d: {
        assertion = d.isLuks;
        message   = "UDisks: ${d.id} is not a configured LUKS partition.";
      }) (hiddenPartitions ++ hiddenMappers)
      ++ map (name: {
        assertion = builtins.hasAttr name containers;
        message   = "UDisks: unknown LUKS container '${name}'.";
      }) hiddenContainers;

    services.udev.extraRules = lib.mkIf (rules != []) (lib.concatStringsSep "\n" rules);
  };
}
