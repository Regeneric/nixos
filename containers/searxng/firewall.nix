{ config, lib, ... }:

let
  cfg         = config.networking.searxng;
  hostAddress = config.containers.searxng.hostAddress;
  port        = if cfg.https then "443" else "80";

  searchix        = config.networking.searchix.enable or false;
  searchixAddress = lib.optionalString searchix config.containers.searchix.localAddress;
  searchixPort    = if config.networking.searchix.https then "443" else "80";
in
{
  config = lib.mkIf cfg.enable {
    containers.searxng.config.networking = {
      firewall = {
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@hostAddress@" "@port@" ]
          [ hostAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_searxng = {
        family  = "inet";
        content = lib.replaceStrings
          [ "@dnsAddress@" "@ifSearchix@" "@searchixAddress@" "@searchixPort@" ]
          [ hostAddress (lib.optionalString (!searchix) "# ") searchixAddress searchixPort ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}