{ config, lib, osConfig, ... }:

let
  inherit (lib) mkOption types;
  cfg = config.programs.steamProfiles;

  option = type: default: mkOption { inherit type default; };
  settings = option (types.attrsOf (types.nullOr
    (types.oneOf [ types.str types.bool types.int types.float ]))) {};

  game = { config, ... }: {
    options = {
      appId         = mkOption { type = types.ints.positive; };
      name          = mkOption { type = types.nonEmptyStr; };
      nativeRuntime = option types.nonEmptyStr "steamlinuxruntime";

      proton = mkOption {
        type    = types.nullOr types.nonEmptyStr;
        default = null;
        apply   = value:
          if value == "native" then config.nativeRuntime else value;
      };

      launchOptions = option types.str "%command%";
      arguments     = option (types.listOf types.str) [];
      environment   = option (types.attrsOf types.str) {};
      feralGameMode = option types.bool false;

      mangoHud = {
        enable = option types.bool false;
        inherit settings;
      };

      gamescope = {
        enable    = option types.bool false;
        extraArgs = option (types.listOf types.str) [];
        inherit settings;
      };

      hyprland = {
        fullscreen = option (types.nullOr types.bool) null;
        workspace  = option (types.nullOr types.ints.positive) null;
        monitor    = option (types.nullOr types.str) null;
      };

      caelestia = {
        gameMode = option types.bool false;
        dnd      = option (types.nullOr types.bool) null;
        replay   = option (types.nullOr types.bool) null;
      };
    };
  };

  user = config.home.username;
  host = osConfig.networking.hostName;

  profile = name:
    let
      base  = ./games + "/${name}.nix";
      local = ../../. + "/${user}/${host}/steam/games/${name}.nix";
    in
    if !builtins.pathExists base then
      throw "Unknown Steam profile: ${name}"
    else
      (lib.evalModules {
        modules = [ game base ] ++ lib.optional (builtins.pathExists local) local;
      }).config;
in
{
  options.programs.steamProfiles = {
    games = option (types.listOf (types.strMatching "[a-z0-9_-]+")) [];

    resolved = mkOption {
      type     = types.listOf types.attrs;
      internal = true;
      readOnly = true;
    };
  };

  config.programs.steamProfiles.resolved = map profile cfg.games;
}