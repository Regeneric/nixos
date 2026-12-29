{ config, lib, pkgs, ... }:

let
  sddm    = config.services.displayManager.sddm;
  state   = config.home-manager.users.hkk.xdg.stateHome;
  scheme  = "${state}/caelestia/scheme.json";
  palette = import ./colours.nix { inherit pkgs; };
in
{
  config = lib.mkIf (sddm.enable && sddm.theme == "caelestia") {
    systemd.paths.caelestia-sddm = {
      wantedBy = [ "multi-user.target" ];
      pathConfig.PathChanged = scheme;
    };

    systemd.services.caelestia-sddm = {
      description = "Sync Caelestia colours to SDDM";
      wantedBy    = [ "multi-user.target" ];
      unitConfig.ConditionPathExists = scheme;

      serviceConfig = {
        Type                     = "oneshot";
        RuntimeDirectory         = "caelestia-sddm";
        RuntimeDirectoryPreserve = "yes";
        ProtectSystem            = "strict";
        ProtectHome              = "read-only";
        PrivateNetwork           = true;
        NoNewPrivileges          = true;
        TimeoutStartSec          = "5s";
      };

      script = ''
        set -euo pipefail
        tmp=$(mktemp "$RUNTIME_DIRECTORY/.theme.XXXXXXXX")
        trap 'rm -f "$tmp"' EXIT

        echo '[General]' > "$tmp"
        ${pkgs.util-linux}/bin/setpriv --reuid=hkk --regid=users --clear-groups \
          ${pkgs.coreutils}/bin/head -c 65536 -- ${lib.escapeShellArg scheme} |
          ${palette} >> "$tmp"
        chmod 0644 "$tmp"
        mv -fT "$tmp" "$RUNTIME_DIRECTORY/theme.conf.user"
      '';
    };
  };
}