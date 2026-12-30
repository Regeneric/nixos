web:
{ config, lib, ... }:

let
  container = config.containers.beszel;
in
{
  config = lib.mkIf config.networking.beszel.enable {
    networking.hosts.${container.localAddress} = [ web.domain ];

    containers.beszel.config.services.nginx = {
      enable                   = true;
      recommendedOptimisation  = lib.mkDefault true;
      recommendedProxySettings = lib.mkDefault true;
      recommendedTlsSettings   = lib.mkDefault true;

      virtualHosts.${web.domain} = {
        listenAddresses = [ container.localAddress ];
        locations."/" = {
          proxyPass       = "http://${web.address}:${toString web.port}";
          proxyWebsockets = true;
          
          extraConfig = ''
            proxy_buffering off;
            proxy_read_timeout 360s;
          '';
        };
        extraConfig = ''
          allow ${container.hostAddress};
          deny all;
        '';
      };
    };
  };
}