clients:
{ config, lib, ... }:

let
  cfg       = config.networking.searchix;
  container = config.containers.searchix;
  port      = if cfg.https then "443" else "80";
in
{
  config = lib.mkIf cfg.enable {
    containers.searchix.config.networking = {
      firewall = {
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@clients@" "@localAddress@" "@port@" ]
          [ (lib.concatStringsSep ", " clients) container.localAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_searchix = {
        family  = "inet";
        content = lib.replaceStrings
          [ "@dnsAddress@" ]
          [ container.hostAddress ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}