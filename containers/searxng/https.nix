{ config, lib, ... }:

let
  cfg       = config.networking.searxng;
  zone      = "itcrowd.net.pl";
  domain    = config.containers.searxng.config.services.searx.domain;
  mount     = "/run/searxng-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "searxng";
      inherit zone mount;
    })
  ];

  options.networking.searxng.https = lib.mkEnableOption "HTTPS for SearXNG";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@searxng.service; then
        ${systemctl} --machine=searxng restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@searxng.service"
    ];

    containers.searxng.config = {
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
}