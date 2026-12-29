{ web, clients }:
{ config, lib, ... }:

let
  cfg       = config.networking.rssbridge;
  container = config.containers.rssbridge;
in
{
  config = lib.mkIf cfg.enable {
    containers.rssbridge.config.networking = {
      firewall = {
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@clients@" "@localAddress@" "@port@" ]
          [ (lib.concatStringsSep ", " clients) container.localAddress (toString web.port) ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_rssbridge = {
        family  = "inet";
        content = lib.replaceStrings
          [ "@dnsAddress@" ]
          [ container.hostAddress ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}