web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.miniflux;
  mount     = "/run/miniflux-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "miniflux";
      inherit zone mount;
    })
  ];

  options.networking.miniflux.https = lib.mkEnableOption "HTTPS for Miniflux";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@miniflux.service; then
        ${systemctl} --machine=miniflux restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@miniflux.service"
    ];

    containers.miniflux.config = {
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