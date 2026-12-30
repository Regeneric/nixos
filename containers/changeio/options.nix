{ config, lib, ... }:

let
  cfg     = config.networking.changeio;
  watches = lib.concatMap builtins.attrValues (builtins.attrValues cfg.watches);
  opt     = type: default: lib.mkOption { inherit type default; };

  watch = with lib.types; submodule {
    options = {
      url      = lib.mkOption { type = strMatching "https?://.+"; };
      interval = opt (strMatching "[1-9][0-9]*[mhd]") "1h";
      selector = opt (nullOr nonEmptyStr) null;
      browser  = opt bool false;
    };
  };
in
{
  options.networking.changeio = {
    enable = lib.mkEnableOption "ChangeDetection.io";

    browser = {
      enable      = lib.mkEnableOption "Chromium for ChangeDetection.io";
      onDemand    = opt lib.types.bool true;
      idleTimeout = opt (lib.types.strMatching "[1-9][0-9]*(s|min|h)") "5min";
    };

    miniflux.enable = lib.mkEnableOption "RSS feeds in Miniflux";
    watches         = opt (lib.types.attrsOf (lib.types.attrsOf watch)) {};
  };

  config.assertions = lib.optionals cfg.enable [
    {
      assertion = cfg.browser.enable || lib.all (w: !w.browser) watches;
      message   = "A browser watch requires networking.changeio.browser.enable.";
    }
    {
      assertion = lib.length (lib.unique (map (w: w.url) watches)) == lib.length watches;
      message   = "ChangeDetection URLs must be unique.";
    }
  ];
}