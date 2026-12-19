{ config, lib, pkgs, ... }:

let
  cfg = config.boot.lanzaboote;
  mb = cfg.measuredBoot;
  root = "/nix/var/secrets/pcrlock";
  components = "${root}/pcrlock.d";
  policy = "${root}/pcrlock.json";
  images = lib.mapAttrsToList (_: c: c.image) config.hkk.storage.luks.containers;

  migrate = pkgs.writeShellApplication {
    name = "hkk-pcrlock-migrate";
    runtimeInputs = with pkgs; [ coreutils diffutils findutils jq util-linux ];
    inheritPath = false;
    text = builtins.readFile ./migrate-pcrlock.sh;
  };

  # systemd's lock-* verbs write to /var/lib/pcrlock.d even when
  # make-policy reads components from a different directory.
  writers = [
    "firmware-code"
    "firmware-config"
    "secureboot-policy"
    "secureboot-authority"
  ];
in
{
  config = lib.mkIf (cfg.enable && mb.enable) {
    boot.lanzaboote.measuredBoot = {
      pcrlockDirectory = lib.mkDefault components;
      pcrlockPolicy    = lib.mkDefault policy;
    };

    # hkk-rebuild's guard runs first. Activation scripts are too late,
    # since switch-to-configuration installs the bootloader before activation.
    system.preSwitchChecks.hkk-pcrlock =
      lib.mkIf (mb.pcrlockDirectory == components && mb.pcrlockPolicy == policy) ''
        case "$2" in
          switch|boot) ${lib.getExe migrate} ${lib.escapeShellArgs ([ root ] ++ images)} ;;
        esac
      '';

    systemd.services = lib.listToAttrs (map (part:
      lib.nameValuePair "systemd-pcrlock-${part}" {
        unitConfig.RequiresMountsFor = [ mb.pcrlockDirectory ];
        serviceConfig.BindPaths = lib.mkIf (mb.pcrlockDirectory != "/var/lib/pcrlock.d")
          [ "${mb.pcrlockDirectory}:/var/lib/pcrlock.d" ];
      }
    ) writers);
  };
}
