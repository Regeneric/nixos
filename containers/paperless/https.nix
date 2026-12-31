web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.paperless;
  mount     = "/run/paperless-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "paperless";
      inherit zone mount;
    })
  ];

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@paperless.service; then
        ${systemctl} --machine=paperless restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@paperless.service"
    ];

    containers.paperless.config = {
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