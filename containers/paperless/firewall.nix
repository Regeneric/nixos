{ config, lib, ... }:

let
  cfg  = config.networking.paperless;
  net  = config.containers.paperless;
  port = if cfg.https then "443" else "80";
in
{
  config = lib.mkIf cfg.enable {
    networking.nftables.tables.hkk_paperless = {
      family  = "inet";
      content = builtins.readFile ./forward.nft;
    };

    containers.paperless.config.networking = {
      firewall = {
        allowPing = false;
        extraInputRules = lib.replaceStrings
          [ "@host@" "@local@" "@port@" ]
          [ net.hostAddress net.localAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_paperless = {
        family  = "inet";
        content = builtins.readFile ./output.nft;
      };
    };
  };
}