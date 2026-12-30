web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.forgejo;
  mount     = "/run/forgejo-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "forgejo";
      inherit zone mount;
    })
  ];

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@forgejo.service; then
        ${systemctl} --machine=forgejo restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@forgejo.service"
    ];

    containers.forgejo.config = {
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