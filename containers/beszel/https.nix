web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.beszel;
  mount     = "/run/beszel-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "beszel";
      inherit zone mount;
    })
  ];

  options.networking.beszel.https = lib.mkEnableOption "HTTPS for Beszel";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@beszel.service; then
        ${systemctl} --machine=beszel restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@beszel.service"
    ];

    containers.beszel.config = {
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