{ config, lib, pkgs, osConfig, ... }:

let
  games     = config.programs.steamProfiles.resolved;
  hudFile   = game: "hkk-steam/${toString game.appId}.conf";
  withHud   = builtins.filter (game: game.mangoHud.enable) games;
  withScope = game: game.gamescope.enable;
  withRapl  = game: game.mangoHud.enable && (game.mangoHud.settings.cpu_power or false);

  hudConfig = game: lib.nameValuePair (hudFile game) {
    text = lib.concatMapAttrsStringSep "\n" (key: value:
      "${key}=${if value == false then "0" else toString value}"
    ) (lib.filterAttrs (_: value: value != null) game.mangoHud.settings) + "\n";
  };

  render = game:
    let
      hud = game.mangoHud.enable;
      env = game.environment // lib.optionalAttrs hud {
        MANGOHUD_CONFIGFILE = "${config.xdg.configHome}/${hudFile game}";
      };

      scope = lib.optionals (withScope game) (
        [ "gamescope" ]
        ++ lib.cli.toCommandLineGNU {} game.gamescope.settings
        ++ game.gamescope.extraArgs
        ++ lib.optional hud "--mangoapp"
        ++ [ "--" ]
      );

      prefix =
        lib.optional (withRapl game) "hkk-rapl"
        ++ lib.optionals (env != {}) ([ "env" ] ++
          lib.mapAttrsToList (k: v: "${k}=${v}") env)
        ++ scope
        ++ lib.optional game.feralGameMode "gamemoderun"
        ++ lib.optional (hud && !withScope game) "mangohud";
    in
    game // {
      launchOptions = lib.concatStringsSep " " (
        map lib.escapeShellArg prefix
        ++ [ (lib.trim game.launchOptions) ]
        ++ map lib.escapeShellArg game.arguments
      );
    };
in
{
  imports = [ ./profiles.nix ./sync.nix ];

  config = lib.mkIf (games != []) {
    assertions = [
      {
        assertion = lib.allUnique (map (game: game.appId) games);
        message   = "Duplicate Steam App ID.";
      }
      {
        assertion = !(lib.any (g: g.feralGameMode) games) || osConfig.programs.gamemode.enable;
        message   = "Feral GameMode requires programs.gamemode.enable on this host.";
      }
      {
        assertion = !(lib.any withRapl games) || (osConfig.services.hkk-game-mode.enable
          && osConfig.services.hkk-game-mode.user == config.home.username);
        message = "CPU power requires hkk-game-mode for the Steam user.";
      }
    ];

    programs.mangohud.enable = lib.mkIf (withHud != []) true;
    home.packages = lib.optional (lib.any withScope games) pkgs.gamescope;

    wayland.windowManager.hyprland = lib.mkIf config.wayland.windowManager.hyprland.enable {
      extraLuaFiles."hkk.steam" = ./windows.lua;
      extraConfig = let
        windows = builtins.listToAttrs (map (g: lib.nameValuePair (toString g.appId) g.hyprland) games);
      in ''require("hkk.steam")(${lib.generators.toLua {} windows})'';
    };

    xdg.configFile = builtins.listToAttrs (map hudConfig withHud) // {
      "hkk-steam/profiles.json".text = builtins.toJSON (map render games);
    };
  };
}