{ config, lib, ... }:

let
  cfg         = config.networking.searxng;
  hostAddress = config.containers.searxng.hostAddress;
  port        = if cfg.https then "443" else "80";
in
{
  config = lib.mkIf cfg.enable {
    containers.searxng.config.networking = {
      firewall = {
        enable    = true;
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@hostAddress@" "@port@" ]
          [ hostAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables = {
        enable = true;

        tables.hkk_searxng = {
          family = "inet";
          content = lib.replaceStrings
            [ "@dnsAddress@" ]
            [ hostAddress ]
            (builtins.readFile ./output.nft);
        };
      };
    };
  };
}