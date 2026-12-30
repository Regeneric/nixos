{ config, lib, ... }:

let
  cfg       = config.networking.beszel;
  container = config.containers.beszel;
  port      = if cfg.https then "443" else "80";
in
{
  config = lib.mkIf cfg.enable {
    networking.nftables.tables.hkk_beszel = {
      family  = "inet";
      content = builtins.readFile ./forward.nft;
    };

    containers.beszel.config.networking = {
      firewall = {
        allowPing       = lib.mkDefault false;
        extraInputRules = lib.replaceStrings
          [ "@host@" "@local@" "@port@" ]
          [ container.hostAddress container.localAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_beszel = {
        family  = "inet";
        content = builtins.readFile ./output.nft;
      };
    };
  };
}