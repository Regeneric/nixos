{ config, lib, ... }:

let
  cfg       = config.networking.searxng;
  container = config.containers.searxng;
  domain    = container.config.services.searx.domain;
in
{
  config = lib.mkIf cfg.enable {
    networking.hosts.${container.localAddress} = [ domain ];

    containers.searxng.config.services.nginx = {
      recommendedOptimisation = lib.mkDefault true;
      recommendedTlsSettings  = lib.mkDefault true;

      virtualHosts.${domain} = {
        listenAddresses = lib.mkDefault [ container.localAddress ];

        extraConfig = ''
          allow ${container.hostAddress};
          deny all;
        '';
      };
    };
  };
}