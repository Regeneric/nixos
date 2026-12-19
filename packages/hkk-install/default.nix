{ self }:

let
  host = "hkk-pc";
  inherit (self.nixosConfigurations.${host}) config pkgs;
  inherit (pkgs) lib;
  disks = lib.attrValues config.disko.devices.disk;
  parts = lib.concatMap (disk: lib.attrValues disk.content.partitions) disks;
  luks = builtins.filter (part: part.content.type == "luks") parts;
  secrets = lib.unique (map (s: s.sopsFile) (lib.attrValues config.sops.secrets));
  boot = config.boot.lanzaboote;
in
assert lib.assertMsg (
  config.networking.hostName == host && config.disko.rootMountPoint == "/mnt" &&
  builtins.length disks == 4 && lib.all (disk: disk.destroy && lib.hasPrefix "/dev/disk/by-id/" disk.device) disks &&
  builtins.length luks == 5 && lib.all (p: p.content.askPassword) luks &&
  config.sops.age.keyFile == "/nix/var/secrets/age.key" && secrets != [] &&
  boot.enable && !boot.allowUnsigned && !config.hkk.secureBoot.tpm.enable
) "hkk-install requires the four-disk hkk-pc layout and its initial, pre-migration configuration.";
# Evaluate the complete host before allowing Disko to run. Build the desktop
# on the target disk via nixos-install, outside the live system's RAM store.
builtins.seq config.system.build.toplevel.drvPath (pkgs.writeShellApplication {
  name = "hkk-install";
  runtimeInputs = with pkgs; [
    coreutils util-linux jq gnused gnugrep age sops sbctl sbsigntool
    nix nixos-install bash
  ];

  text = ''
    host=${lib.escapeShellArg host}
    source=${lib.escapeShellArg self.outPath}
    disks=( ${lib.escapeShellArgs (map (disk: disk.device) disks)} )
    mappers=( ${lib.escapeShellArgs (map (part: part.content.name) luks)} )
    part_ids=( ${lib.escapeShellArgs (map (part: part.uuid) luks)} )
    secrets=( ${lib.escapeShellArgs secrets} )
    root=${lib.escapeShellArg config.fileSystems."/".device}
    esp=${lib.escapeShellArg config.fileSystems."/boot".device}
    age_path=${lib.escapeShellArg config.sops.age.keyFile}
    pki=${lib.escapeShellArg (toString boot.pkiBundle)}
    sbctl_config=${config.environment.etc."sbctl/sbctl.conf".source}
    disko=${config.system.build.destroyFormatMount}/bin/disko-destroy-format-mount
  '' + builtins.readFile ./install.sh;
})
