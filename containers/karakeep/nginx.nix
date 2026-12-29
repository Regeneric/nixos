web:
{ config, lib, ... }:

let
  container = config.containers.karakeep;
  miniflux  = config.containers.miniflux.localAddress;
  proxyPass = "http://${web.address}:${toString web.port}";
in
{
  config = lib.mkIf config.networking.karakeep.enable {
    networking.hosts.${container.localAddress} = [ web.domain ];

    containers.karakeep.config.services.nginx = {
      enable                   = true;
      recommendedOptimisation  = lib.mkDefault true;
      recommendedProxySettings = lib.mkDefault true;
      recommendedTlsSettings   = lib.mkDefault true;
      clientMaxBodySize        = lib.mkDefault "64m";

      virtualHosts.${web.domain} = {
        listenAddresses = [ container.localAddress ];

        locations."/" = {
          inherit proxyPass;
          extraConfig = "proxy_buffering off;";
        };

        locations."~ ^/api/v1/bookmarks(/[a-zA-Z0-9_-]+/tags)?$" =
          lib.mkIf config.networking.miniflux.karakeep {
            inherit proxyPass;
            extraConfig = ''
              allow ${container.hostAddress};
              allow ${miniflux};
              deny all;
              limit_except POST {
                allow ${container.hostAddress};
                deny all;
              }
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