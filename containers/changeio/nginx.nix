{ net, web, client }:
{ lib, ... }:

{
  services.nginx = {
    enable                   = true;
    recommendedOptimisation  = true;
    recommendedTlsSettings   = true;
    recommendedProxySettings = true;
    appendHttpConfig         = "access_log off;";
    logError                 = "stderr error";

    virtualHosts.${web.domain} = {
      listenAddresses = [ net.localAddress ];
      extraConfig = ''
        allow ${net.hostAddress};
        deny all;
      '';

      locations."/" = {
        proxyPass       = "http://127.0.0.1:5000";
        proxyWebsockets = true;
        extraConfig     = "proxy_read_timeout 300s;";
      };

      locations."^~ /feeds/" = lib.mkIf (client != null) {
        alias = "/run/changeio-rss/";
        extraConfig = ''
          allow ${client};
          allow ${net.hostAddress};
          deny all;
          if ($uri !~ "^/feeds/[0-9a-f]{64}[.]xml$") { return 404; }
          limit_except GET { deny all; }
          disable_symlinks on;
          types { application/rss+xml xml; }
        '';
      };
    };
  };
}