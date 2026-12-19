{
  lib,
  writeShellApplication,
  coreutils,
  util-linux,
  cryptsetup,
  efibootmgr,
  systemd,
  gnugrep,
  btrfs-progs,
  diffutils,
  jq,
  nix,
  sbsigntool,
  openssl,
  binutils-unwrapped,
  disk,
  cleanup ? {},
  rescueConfig ? null,
  keyStore ? null,
  pcrlockPolicy ? null,
  pkiBundle ? null,
  rescuePartition ? "rescue",
  espPartition ? "ESP",
}:

let
  partitions = disk.content.partitions;
  root = partitions.${rescuePartition};
  esp = partitions.${espPartition};
  partID = part:
    assert lib.assertMsg (part.uuid != null)
      "hkk-rescue requires explicit GPT partition UUIDs.";
    lib.toLower part.uuid;

  # Only the PC receives the deployment tools. Never make Rescue depend on them.
  deploy = rescueConfig != null;
  autoCleanup = cleanup.enable or true;
  keep = cleanup.keep or 3;
  cfg = rescueConfig;
  mapper = root.content.name;
  deployment = lib.optionalString deploy (
    assert lib.assertMsg (builtins.isBool autoCleanup && builtins.isInt keep && keep > 0)
      "hkk-rescue requires a boolean cleanup.enable and a positive integer cleanup.keep.";
    assert lib.assertMsg (
      cfg.networking.hostName == "hkk-rescue" &&
      cfg.boot.lanzaboote.enable && !cfg.boot.lanzaboote.measuredBoot.enable &&
      !cfg.boot.loader.efi.canTouchEfiVariables &&
      cfg.boot.initrd.luks.devices.${mapper}.device == "/dev/disk/by-partuuid/${partID root}" &&
      cfg.fileSystems."/boot".device == "/dev/disk/by-partuuid/${partID esp}" &&
      cfg.systemd.services ? hkk-rescue-verify &&
      lib.all (name: builtins.hasAttr "/@${name}" root.content.content.subvolumes)
        [ "root" "nix" "var_log" ] &&
      keyStore != null && keyStore.onDemand && pcrlockPolicy != null && pkiBundle != null
    ) "hkk-rescue: inconsistent Rescue layout, boot verification or key store configuration.";
    ''
      target=${cfg.system.build.toplevel}
      lzbt=${lib.getExe cfg.boot.lanzaboote.package}
      boot_systemd=${cfg.systemd.package}
      mapper=${lib.escapeShellArg mapper}
      key_image=${lib.escapeShellArg keyStore.image}
      policy=${lib.escapeShellArg pcrlockPolicy}
      keys=${lib.escapeShellArg "${pkiBundle}/keys/db"}
      auto_cleanup=${lib.boolToString autoCleanup}
      keep=${toString keep}
    ''
  );
in
assert lib.assertMsg (
  disk.content.type == "gpt" && partID root != partID esp &&
  root.content.type == "luks" && !root.content.initrdUnlock &&
  root.content.content.type == "btrfs" &&
  lib.elem (lib.toLower esp.type) [ "ef00" "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" ] &&
  esp.content.type == "filesystem" && esp.content.format == "vfat"
) "hkk-rescue requires a dedicated ESP and a separate LUKS/Btrfs partition.";
writeShellApplication {
  name = "hkk-rescue";
  runtimeInputs = [ coreutils util-linux cryptsetup efibootmgr systemd gnugrep ]
    ++ lib.optionals deploy [ btrfs-progs diffutils jq nix sbsigntool openssl binutils-unwrapped ];
  inheritPath = false;

  text = ''
    disk=${lib.escapeShellArg disk.device}
    esp_id=${lib.escapeShellArg (partID esp)}
    root_id=${lib.escapeShellArg (partID root)}
    target=
  '' + deployment
     + builtins.readFile ./devices.sh
     + builtins.readFile ./uefi.sh
     + lib.optionalString deploy (builtins.readFile ./mounts.sh
       + builtins.readFile ./bootloader.sh
       + builtins.readFile ./generations.sh
       + builtins.readFile ./deploy.sh)
     + builtins.readFile ./hkk-rescue.sh;
}
