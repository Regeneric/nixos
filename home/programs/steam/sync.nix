{ config, lib, pkgs, ... }:

let
  cfg      = config.programs.steamProfiles;
  profiles = config.xdg.configFile."hkk-steam/profiles.json".source;
in
{
  config = lib.mkIf (cfg.games != []) {
    systemd.user.services.hkk-steam-sync = {
      Unit.Description = "Apply Steam profiles when Steam is closed";
      Install.WantedBy = [ "default.target" ];

      Service = {
        Type            = "exec";
        RemainAfterExit = true;
        ExecStart       = "${pkgs.python3}/bin/python3 -IB ${./sync.py} ${profiles}";
      };
    };
  };
}