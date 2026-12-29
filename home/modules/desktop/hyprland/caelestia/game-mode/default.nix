{ config, lib, osConfig, pkgs, ... }:

let
  cfg    = config.programs.caelestia;
  game   = osConfig.services.hkk-game-mode;
  steam  = cfg.gameMode.steam;
  python = "${pkgs.python3}/bin/python3";
  script = ./game-mode.py;

  launcher = pkgs.writeShellScriptBin "hkk-game-mode" ''
    exec ${python} -IB ${script} run "$@"
  '';
in
{
  options.programs.caelestia.gameMode = {
    enable = lib.mkEnableOption "system integration for Caelestia Game Mode";

    steam = {
      enable = lib.mkEnableOption "automatic Game Mode for Steam games";

      disableDelay = lib.mkOption {
        type        = lib.types.ints.unsigned;
        default     = 3;
        description = "Seconds to wait after the last automatic or explicit game exits.";
      };

      exclude = lib.mkOption {
        type        = lib.types.listOf lib.types.ints.positive;
        default     = [];
        description = "Steam AppIDs excluded from automatic detection only.";
      };
    };
  };

  config = lib.mkIf (cfg.enable && cfg.gameMode.enable) {
    assertions = [
      {
        assertion = game.enable && game.user == config.home.username;
        message   = "Enable services.hkk-game-mode for this user.";
      }
    ];

    programs.caelestia.extraShellPatches = [
      ../../../../../../patches/caelestia/game-mode.patch
    ];

    home.packages = [ launcher ];

    systemd.user.services.hkk-steam-game-mode = {
      Unit = {
        Description = "Caelestia Game Mode for Steam and explicit launches";
        PartOf      = [ cfg.systemd.target ];
        After       = [ cfg.systemd.target "caelestia.service" ];
      };

      Service = {
        ExecStart = lib.escapeShellArgs ([
          python "-IB" "${script}" "watch"
          (lib.getExe cfg.cli.package)
          (toString steam.disableDelay)
        ] ++ lib.optionals steam.enable ([
          "${pkgs.coreutils}/bin/tail"
        ] ++ map toString steam.exclude));
        
        RuntimeDirectory     = "hkk-steam-game-mode";
        RuntimeDirectoryMode = "0700";
        Restart              = "on-failure";
        RestartSec           = 2;
      };

      Install.WantedBy = [ cfg.systemd.target ];
    };
  };
}