web:
{ config, lib, ... }:

let
  container = config.containers.miniflux;
in
{
  config = lib.mkIf config.networking.miniflux.enable {
    networking.hosts.${container.localAddress} = [ web.domain ];

    containers.miniflux.config.services.nginx = {
      enable                   = true;
      recommendedOptimisation  = lib.mkDefault true;
      recommendedProxySettings = lib.mkDefault true;
      recommendedTlsSettings   = lib.mkDefault true;

      virtualHosts.${web.domain} = {
        listenAddresses = [ container.localAddress ];
        locations."/".proxyPass = "http://${web.address}:${toString web.port}";

        extraConfig = ''
          allow ${container.hostAddress};
          deny all;
        '';
      };
    };
  };
}