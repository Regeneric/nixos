{ config, lib, ... }:

let
  cfg       = config.networking.searxng;
  zone      = "itcrowd.net.pl";
  domain    = config.containers.searxng.config.services.searx.domain;
  certDir   = config.security.acme.certs.${zone}.directory;
  mount     = "/run/searxng-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  options.networking.searxng.https = lib.mkEnableOption "HTTPS for SearXNG";

  config = lib.mkIf (cfg.enable && cfg.https) (lib.mkMerge [
    {
      networking.acme.${zone}.enable = lib.mkOverride 90 true;

      assertions = [
        {
          assertion = config.networking.acme.${zone}.enable;
          message   = "SearXNG HTTPS requires ACME for ${zone}.";
        }
      ];
    }

    (lib.mkIf config.networking.acme.${zone}.enable {
      security.acme.certs.${zone}.postRun = lib.mkAfter ''
        if ${systemctl} is-active --quiet container@searxng.service; then
          ${systemctl} --machine=searxng restart nginx.service
        fi
      '';

      systemd.services."acme-order-renew-${zone}".after = [
        "container@searxng.service"
      ];

      systemd.services."container@searxng" = {
        requires = [ "acme-${zone}.service" ];
        after    = [ "acme-${zone}.service" ];
      };

      containers.searxng = {
        bindMounts.${mount} = {
          hostPath   = certDir;
          isReadOnly = true;
        };

        config = {
          services.nginx.virtualHosts.${domain} = {
            onlySSL           = true;
            sslCertificate    = "${creds}/fullchain.pem";
            sslCertificateKey = "${creds}/key.pem";
          };

          systemd.services.nginx.serviceConfig.LoadCredential = [
            "fullchain.pem:${mount}/fullchain.pem"
            "key.pem:${mount}/key.pem"
          ];
        };
      };
    })
  ]);
}