{ lib, pkgs, specialArgs, ... }:

let
  verify = pkgs.writeShellApplication {
    name = "hkk-rescue-verify";
    runtimeInputs = with pkgs; [ coreutils util-linux jq ];
    text = builtins.readFile ./verify.sh;
  };
in
{
  # Keep the fingerprint with the generation, including when a newer PC
  # configuration is used to resume or inspect an older installation.
  system.systemBuilderCommands = lib.mkIf (specialArgs ? hkkPcRestorePlan) ''
    sha256sum < ${specialArgs.hkkPcRestorePlan} | cut -d' ' -f1 > "$out/hkk-rescue-plan.sha256"
  '';

  systemd.services.hkk-rescue-verify = {
    description = "Confirm the booted Rescue generation and its Btrfs mounts";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" "getty.target" ];
    unitConfig = {
      RequiresMountsFor = "/nix /var/log";
      ConditionPathExists = "/nix/var/hkk-rescue/current.json";
    };
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${verify}/bin/hkk-rescue-verify";
      UMask = "0077";
    };
  };
}
