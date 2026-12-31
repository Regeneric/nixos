{ net, web }:
{ lib, ... }:

{
  services.paperless.settings.PAPERLESS_PROXY_SSL_HEADER = [
    "HTTP_X_FORWARDED_PROTO" "https"
  ];

  services.nginx = {
    enable                   = true;
    recommendedOptimisation  = true;
    recommendedTlsSettings   = true;
    recommendedProxySettings = true;
    clientMaxBodySize        = lib.mkDefault "256m";
    proxyTimeout             = "300s";
    appendHttpConfig         = "access_log off;";
    logError                 = "stderr error";

    virtualHosts.${web.domain} = {
      listenAddresses = [ net.localAddress ];
      extraConfig = ''
        allow ${net.hostAddress};
        deny all;
      '';

      locations."/" = {
        proxyPass       = "http://${web.address}:${toString web.port}";
        proxyWebsockets = true;
        extraConfig     = "proxy_request_buffering off;";
      };
    };
  };
}