{ config, lib, pkgs, ... }:

let
  cfg        = config.hkk.sops.tpm;
  base       = "/nix/var/secrets";
  mountPoint = "${base}/age";
in
{
  options.hkk.sops.tpm.enable =
    lib.mkEnableOption "TPM protection for the SOPS age identity";

  config = lib.mkMerge [
    {
      environment.systemPackages = with pkgs; [
        sops
        age
      ];

      sops = {
        defaultSopsFormat = lib.mkDefault "yaml";

        age = {
          keyFile = lib.mkDefault (
            if cfg.enable
            then "${mountPoint}/age.key"
            else "${base}/age.key"
          );

          generateKey = lib.mkDefault false;
          sshKeyPaths = [];
        };

        gnupg.sshKeyPaths = [];
      };
    }

    (lib.mkIf cfg.enable {
      hkk.storage.luks.containers.sops-age = {
        image      = "${base}/age.luks";
        mountpoint = mountPoint;
      };
    })
  ];
}
