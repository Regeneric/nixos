{ config, lib, pkgs, ... }:

let
  cfg = config.networking.paperless;
  ct  = config.containers.paperless.config;
  app = ct.services.paperless;
  uid = toString ct.users.users.${app.user}.uid;
  gid = toString ct.users.groups.${app.group}.gid;
in
{
  config = lib.mkIf cfg.enable {
    systemd.services."container@paperless" = {
      unitConfig = {
        RequiresMountsFor      = [ cfg.mount ];
        AssertPathIsMountPoint = cfg.mount;
      };

      serviceConfig = {
        PrivateMounts    = true;
        RuntimeDirectory = [ "paperless-media" "paperless-consume" ];
      };

      script = lib.mkBefore ''
        (
          base=${lib.escapeShellArg cfg.mount}
          user=${lib.escapeShellArg cfg.user}
          hostUid=$(id -u -- "$user")
          hostGid=$(id -g -- "$user")

          bindPaperlessDir() (
            parent=$1
            owner=$2
            target=$3
            shift 3

            cd -P -- "$base"
            [[ -d "$parent" ]] || mkdir -m 0755 -- "$parent"
            cd -P -- "$parent"
            [[ "$(pwd -P)" == "$base/$parent" ]] || exit 1

            [[ -d paperless ]] || mkdir -m 0700 paperless
            cd -P -- paperless
            [[ "$(pwd -P)" == "$base/$parent/paperless" ]] || exit 1

            chown "$owner" .
            chmod 0700 .
            ${pkgs.util-linux}/bin/mount --no-canonicalize --bind "$@" . "$target"
          )

          bindPaperlessDir documents ${uid}:${gid} /run/paperless-media
          bindPaperlessDir imports "$hostUid:$hostGid" /run/paperless-consume \
            --map-users "$hostUid:${uid}:1" --map-groups "$hostGid:${gid}:1"
        )
      '';
    };

    containers.paperless.bindMounts = {
      ${app.mediaDir} = {
        hostPath   = "/run/paperless-media";
        isReadOnly = false;
      };

      ${app.consumptionDir} = {
        hostPath   = "/run/paperless-consume";
        isReadOnly = false;
      };
    };
  };
}