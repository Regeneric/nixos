{ config, lib, pkgs, ... }:

let
  tool = import ../packages/hkk-restore { inherit pkgs; };
  plan = import ../packages/hkk-restore/plan.nix {
    inherit lib;
    host           = config.networking.hostName;
    disks          = config.disko.devices.disk;
    efiMountPoint  = config.boot.loader.efi.efiSysMountPoint;
    secureBootLuks = config.hkk.secureBoot.tpm.enable;
  };
in
{
  environment.systemPackages = [ tool ];

  systemd.services.hkk-restore-verify = {
    description = "Verify restored Btrfs mounts and NixOS generation";
    wantedBy    = [ "multi-user.target" ];
    before      = [ "hkk-snapshot-boot.service" "hkk-snapshot-cleanup.service" ];
    
    unitConfig = {
      ConditionPathExists = "/nix/var/hkk-snapshots/.restore.json";
      RequiresMountsFor   = "/nix /home";
    };
    
    serviceConfig = {
      Type      = "oneshot";
      ExecStart = "${lib.getExe tool} verify-boot";
    };
  };

  system.build.hkkRestorePlan = pkgs.writeText
    "hkk-restore-${plan.host}.json" (builtins.toJSON plan);

  # A regular file can be read offline without resolving a link into Rescue's /nix.
  system.systemBuilderCommands = ''
    install -Dm0444 ${config.system.build.hkkRestorePlan} "$out/hkk-restore/host.json"
    echo 1 > "$out/hkk-restore-version"
  '';
}
