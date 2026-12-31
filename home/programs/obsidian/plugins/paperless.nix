{ config, lib, osConfig, pkgs, ... }:

let
  cfg   = osConfig.networking.paperless or {};
  web   = import ../../../../containers/paperless/web.nix cfg;
  token = osConfig.sops.secrets."paperless/obsidian-token".path;

  asset = name: sha256: pkgs.fetchurl {
    inherit sha256;
    url = "https://github.com/ItsAnhReal/obsidian-paperless-sync/releases/download/0.2.0/${name}";
  };

  source = pkgs.obsidianPlugins.paperless-sync or (pkgs.linkFarm "paperless-sync-0.2.0" {
    "main.js" = asset "main.js" "811bfa643a2def0447801cd06563fc26700b471ef6616151cc1e46c40fcc2605";
    "manifest.json" = asset "manifest.json" "5dbc68b5e8f04766014b1ccf546f537545ee0a383a4e69247628a80eb0fbc172";
  });

  plugin = pkgs.runCommandLocal "obsidian-paperless-sync" {
    passthru.manifestId = "paperless-sync";
  } ''
    mkdir -p "$out"
    cp -RL --no-preserve=mode ${source}/. "$out/"
    substituteInPlace "$out/main.js" \
      --replace-fail 'this.settings.tokenSecret===""?null:this.app.secretStorage.getSecret(this.settings.tokenSecret)' \
        'this.settings.serverUrl==="${web.baseURL}"?require("fs").readFileSync("${token}","utf8").trim():null'
  '';

  pluginsFor = includeTags:
    config.programs.obsidian.defaultSettings.communityPlugins ++ [{
      pkg = plugin;

      settings = {
        inherit includeTags;
        serverUrl           = web.baseURL;
        folder              = "Paperless";
        excludeTags         = "";
        includeCustomFields = false;
        contentMode         = "all";
        includeNotes        = true;
        syncIntervalMinutes = 5;
      };
    }];
in
{
  config = lib.mkIf (
    (cfg.enable or false) && (cfg.obsidian.enable or false)
    && cfg.user == config.home.username
  ) {
    programs.obsidian.vaults = {
      personal.settings.communityPlugins = pluginsFor "";
      conpeek.settings.communityPlugins  = pluginsFor "conpeek";
      itc.settings.communityPlugins      = pluginsFor "itc";
    };
  };
}