{ config, lib, ... }:

let
  cfg       = config.networking.miniflux;
  container = config.containers.miniflux;
  port      = if cfg.https then "443" else "80";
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
          [ "@hostAddress@" ]
          [ container.hostAddress ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}