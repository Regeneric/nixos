{ net, web }:

{
  services.nginx = {
    enable                   = true;
    recommendedOptimisation  = true;
    recommendedTlsSettings   = true;
    recommendedProxySettings = true;

    streamConfig = ''
      server {
        listen ${net.localAddress}:22;
        allow ${net.hostAddress};
        deny all;
        proxy_pass ${web.address}:${toString web.sshPort};
      }
    '';

    virtualHosts.${web.domain} = {
      listenAddresses = [ net.localAddress ];
      extraConfig = ''
        allow ${net.hostAddress};
        deny all;
        client_max_body_size 0;
      '';

      locations."/" = {
        proxyPass       = "http://${web.address}:${toString web.port}";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_request_buffering off;
          proxy_read_timeout 600s;
        '';
      };
    };
  };
}