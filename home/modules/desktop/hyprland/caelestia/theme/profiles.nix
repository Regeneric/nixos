{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;
  cli = lib.getExe cfg.cli.package;
  hex = lib.types.strMatching "#[0-9a-fA-F]{6}";

  refresh = pkgs.writeShellScript "caelestia-wallpaper-profile" ''
    if [[ $(${cli} scheme get --name) == dynamic ]]; then
      exec ${cli} scheme set --name dynamic
    fi
  '';
in
{
  options.hkk.caelestia.wallpapers = lib.mkOption {
    default = {};
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        color = lib.mkOption { type = hex; };

        flavour = lib.mkOption {
          type = lib.types.enum [
            "monochrome" "neutral" "tonalspot" "vibrant" "expressive"
            "fidelity" "content" "rainbow" "fruitsalad" "cmf"
          ];
          default = "fidelity";
        };

        mode = lib.mkOption {
          type = lib.types.enum [ "dark" "light" ];
          default = "dark";
        };

        bar = lib.mkOption {
          default = {};
          type = lib.types.submodule {
            options = lib.genAttrs [ "logo" "activeWindow" "clock" "power" ] (_: lib.mkOption {
              type = lib.types.nullOr (lib.types.either hex (lib.types.enum [
                "primary" "secondary" "tertiary" "onSurface" "onSurfaceVariant" "error"
              ]));
              default = null;
            });
          };
        };

        overrides = lib.mkOption {
          type    = lib.types.attrsOf hex;
          default = {};
        };
      };
    });
  };

  config.systemd.user.services.caelestia = lib.mkIf (cfg.enable && cfg.systemd.enable && cfg.cli.enable) {
    Unit.X-Restart-Triggers = [ "${config.xdg.configFile."caelestia/config.json".source}" ];
    Service.ExecStartPre = lib.mkBefore [ "-${refresh}" ];
  };
}