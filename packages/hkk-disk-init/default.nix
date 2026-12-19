{
  lib,
  writeShellApplication,
  writeText,
  coreutils,
  cryptsetup,
  e2fsprogs,
  util-linux,
  systemd,
  jq,
  python3,
  gptfdisk,
  btrfs-progs,
  xfsprogs,
  devices,
  keyDirectory,
  image,
  pcrlockPolicy,
  onDemandStores ? {},
}:

let
  # Only the boot store participates in whole-disk maintenance.
  stores = [
    { name = "disks"; inherit image keyDirectory devices; }
  ] ++ lib.mapAttrsToList (name: store:
    assert lib.assertMsg (store.onDemand && name != "disks")
      "hkk-disk-init: '${name}' must be a separate on-demand container.";
    {
      inherit name;
      inherit (store) image devices;
      keyDirectory = store.mountpoint;
    }
  ) onDemandStores;

  volumes = lib.concatMap (store: store.devices) stores;
  paths = lib.concatMap (store: [ store.image "${store.image}.pending" store.keyDirectory ]) stores;
  plan =
    assert lib.assertMsg (lib.allUnique paths)
      "hkk-disk-init: conflicting key store paths.";
    assert lib.assertMsg (lib.allUnique (map (d: d.name) volumes) &&
      lib.allUnique (map (d: d.device) volumes))
      "hkk-disk-init: duplicate LUKS mapping or device across key stores.";
    writeText "hkk-disk-plan.json" (builtins.toJSON stores);
in
writeShellApplication {
  name = "hkk-disk-init";

  runtimeInputs = [
    coreutils
    cryptsetup
    e2fsprogs
    util-linux
    systemd
    jq
    gptfdisk
    btrfs-progs
    xfsprogs
  ];

  text = lib.replaceStrings
    [ "@systemd@" "@pcrlockPolicy@" "@plan@" "@python@" "@manager@" ]
    [ "${systemd}" pcrlockPolicy "${plan}" "${python3}/bin/python3" "${./manage.py}" ]
    (builtins.readFile ./init.sh);
}
