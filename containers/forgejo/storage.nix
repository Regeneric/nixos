{ config, lib, pkgs, ... }:

let
  cfg   = config.networking.forgejo;
  stage = "/run/forgejo-repositories";
  repos = config.containers.forgejo.config.services.forgejo.repositoryRoot;
in
{
  config = lib.mkIf cfg.enable {
    systemd.services."container@forgejo" = {
      unitConfig = {
        RequiresMountsFor      = [ cfg.mount ];
        AssertPathIsMountPoint = cfg.mount;
      };

      serviceConfig = {
        PrivateMounts    = true;
        RuntimeDirectory = [ "forgejo-repositories" ];
      };

      # Keep the checked directory open while binding it for nspawn.
      script = lib.mkBefore ''
        (
          base=${lib.escapeShellArg cfg.mount}
          cd -P -- "$base"
          for part in archives forgejo; do
            base="$base/$part"
            [[ -d "$part" ]] || mkdir -m 0750 -- "$part"
            cd -P -- "$part"
            [[ "$(pwd -P)" == "$base" ]] || exit 1
          done
          ${pkgs.util-linux}/bin/mount --no-canonicalize --bind . ${stage}
        )
      '';
    };

    containers.forgejo.bindMounts.${repos} = {
      hostPath   = stage;
      isReadOnly = false;
    };
  };
}