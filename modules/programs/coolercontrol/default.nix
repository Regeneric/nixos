{ config, lib, pkgs, ... }:

let
  cfg = config.programs.coolercontrol;
  dir = "/var/lib/coolercontrol-nix";
in
{
  options.programs.coolercontrol.configFile = lib.mkOption {
    type    = lib.types.nullOr lib.types.path;
    default = null;
  };

  config = lib.mkIf (cfg.enable && cfg.configFile != null) {
    systemd.services.coolercontrold = {
      environment.CC_CONFIG_DIR = dir;

      serviceConfig = {
        StateDirectory     = "coolercontrol-nix";
        StateDirectoryMode = "0700";
      };

      preStart = ''
        ${pkgs.coreutils}/bin/install -m 0600 ${cfg.configFile} ${dir}/config.toml
      '';
    };
  };
}