{ config, lib, ... }:

let
  cfg       = config.networking.miniflux;
  container = config.containers.miniflux;
  port      = if cfg.https then "443" else "80";

  bridge    = config.networking.rssbridge;
  web       = import ../rssbridge/web.nix bridge;

  link      = lib.optionalString bridge.enable (lib.replaceStrings
    [ "@address@" "@port@" "@nginxUid@" ]
    [
      config.containers.rssbridge.localAddress
      (toString web.port)
      (toString container.config.users.users.nginx.uid)
    ]
    (builtins.readFile ./rssbridge.nft)
  );
in
{
  config = lib.mkIf cfg.enable {
    containers.miniflux.config.networking = {
      firewall = {
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@hostAddress@" "@localAddress@" "@port@" ]
          [ container.hostAddress container.localAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_miniflux = {
        family  = "inet";
        content = lib.replaceStrings
          [ "@hostAddress@" "@linkRules@" ]
          [ container.hostAddress link ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}