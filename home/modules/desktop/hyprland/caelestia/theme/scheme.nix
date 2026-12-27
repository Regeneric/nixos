{ config, lib, pkgs, ... }:

let
  cfg      = config.programs.caelestia;
  defaults = config.hkk.caelestia.defaults;
  state    = "${config.xdg.stateHome}/caelestia";

  wallpaper = "${config.hkk.caelestia.paths.wallpapersDir}/${defaults.wallpaper}";

  rule = pkgs.writeText "caelestia-wallpaper.conf" ''
    f ${state}/wallpaper/path.txt 0600 - - - ${wallpaper}
  '';
in
{
  options.hkk.caelestia.defaults = {
    wallpaper = lib.mkOption {
      type    = lib.types.singleLineStr;
      default = "akira1.png";
    };

    scheme = lib.mkOption {
      type    = lib.types.nonEmptyStr;
      default = "dynamic";
    };

    mode = lib.mkOption {
      type    = lib.types.enum [ "dark" "light" ];
      default = "dark";
    };
  };

  options.hkk.caelestia.scheme.smart = {
    mode = lib.mkOption {
      type    = lib.types.bool;
      default = false;
    };

    flavour = lib.mkOption {
      type    = lib.types.bool;
      default = true;
    };
  };

  config = lib.mkIf (cfg.enable && cfg.systemd.enable && cfg.cli.enable) {
    systemd.user.services = {
      caelestia.Unit = {
        Wants = [ "caelestia-init.service" ];
        After = [ "caelestia-init.service" ];
      };

      caelestia-init = {
        Unit = {
          Description = "Initialize Caelestia wallpaper and colour scheme";
          ConditionPathExists = [
            "|!${state}/wallpaper/path.txt"
            "|!${state}/scheme.json"
          ];
        };

        Service = {
          Type = "oneshot";
          ExecStartPre = "${pkgs.systemd}/bin/systemd-tmpfiles --user --create ${rule}";
          ExecStart = lib.hm.strings.escapeSystemdExecArgs [
            (lib.getExe cfg.cli.package)
            "scheme" "set"
            "--name" defaults.scheme
            "--mode" defaults.mode
          ];
        };
      };
    };
  };
}