{ systems ? import ./systems.nix, luksFiles ? "" }:

# Only the selected host is evaluated. Keep the system derivation out of the
# live store while ensuring the complete initial configuration evaluates.
let
  targets = import ./targets.nix;
  makePlan = host: system:
    let
      inherit (systems.${host}) config pkgs;
      inherit (pkgs) lib;
      disks = lib.attrValues config.disko.devices.disk;
      parts = lib.concatMap (disk: lib.attrValues disk.content.partitions) disks;
      luks = builtins.filter (part: part.content.type == "luks") parts;
      # Only Disko needs the runtime paths. Keep the installed configuration
      # and its interactive LUKS settings unchanged.
      paths = if luksFiles == "" then [] else lib.splitString " " luksFiles;
      passwords = lib.listToAttrs (map (path: lib.nameValuePair (builtins.baseNameOf path) path) paths);
      withPassword = _: part: part.content.type == "luks" && passwords ? ${part.content.name};
      installer = if paths == [] then systems.${host} else
        systems.${host}.extendModules {
          modules = [{
            disko.devices.disk = lib.mapAttrs (_: disk: {
              content.partitions = lib.mapAttrs (_: part: {
                content = {
                  askPassword = lib.mkForce false;
                  passwordFile = passwords.${part.content.name};
                };
              }) (lib.filterAttrs withPassword disk.content.partitions);
            }) config.disko.devices.disk;
          }];
        };
      secrets = lib.unique (map (s: s.sopsFile) (lib.attrValues config.sops.secrets));
      boot = config.boot.lanzaboote;
      pi = system == "aarch64-linux";
      bootPath = if pi then "/boot/firmware" else "/boot";
      bootFs = config.fileSystems.${bootPath};
      root = config.fileSystems."/".device;
      validDisk = disk: disk.destroy && disk.content.type == "gpt" && (
        if host == "hkk-vm" then disk.device == "/dev/vda"
        else lib.hasPrefix "/dev/disk/by-id/" disk.device
      );
      piLoader = config.boot.loader.raspberry-pi;
      pc = host == "hkk-pc";
    in
    assert lib.assertMsg (lib.all (path:
      builtins.match "/run/hkk-install\\.[[:alnum:]]+/luks/[[:alnum:]_.-]+" path != null &&
      lib.elem (builtins.baseNameOf path) (map (p: p.content.name) luks)
    ) paths) "hkk-install: invalid LUKS password path or unknown mapper for ${host}";
    assert lib.assertMsg (
      config.networking.hostName == host && pkgs.stdenv.hostPlatform.system == system &&
      config.disko.rootMountPoint == "/mnt" && lib.all validDisk disks &&
      builtins.length disks == (if pc then 4 else 1) &&
      builtins.length luks == (if pc then 5 else 1) &&
      lib.all (p: p.content.askPassword && p.uuid != null) luks &&
      lib.allUnique (map (p: p.content.name) luks) &&
      lib.allUnique (map (p: p.uuid) luks) &&
      root == "/dev/mapper/cryptroot" && config.fileSystems."/nix".device == root &&
      (pc -> lib.all (name: builtins.hasAttr "hkk-luks-prompt-${name}" config.boot.initrd.systemd.services)
        [ "cryptwork" "cryptstorage1" "cryptstorage2" ])
    ) "hkk-install: unexpected Disko layout or missing LUKS prompts for ${host}";
    assert lib.assertMsg (
      config.sops.age.keyFile == "/nix/var/secrets/age.key" && secrets != [] &&
      !config.hkk.sops.tpm.enable && !config.hkk.secureBoot.tpm.enable
    ) "hkk-install: expected a pre-migration key configuration for ${host}";
    assert lib.assertMsg (
      bootFs.fsType == "vfat" && lib.hasPrefix "/dev/disk/by-partuuid/" bootFs.device &&
      (if pi then !boot.enable && piLoader.enable && piLoader.bootloader == "kernel" &&
        piLoader.firmwarePath == bootPath && piLoader.nixosGenerationsDir == "nixos"
       else boot.enable && !boot.allowUnsigned && boot.pkiBundle == "/nix/var/secrets/secureboot")
    ) "hkk-install: unsupported boot configuration for ${host}";
    builtins.seq config.system.build.toplevel.drvPath (
      pkgs.writeText "hkk-install-${host}.json" (builtins.toJSON ({
        inherit host system secrets root bootPath;
        disks = map (d: d.device) disks;
        encrypted = map (p: { inherit (p) uuid; inherit (p.content) name; }) luks;
        bootDevice = bootFs.device;
        agePath = config.sops.age.keyFile;
        disko = "${installer.config.system.build.destroyFormatMount}/bin/disko-destroy-format-mount";
      } // lib.optionalAttrs (!pi) {
        pki = toString boot.pkiBundle;
        sbctlConfig = config.environment.etc."sbctl/sbctl.conf".source;
      }))
    );
in
builtins.mapAttrs makePlan targets
