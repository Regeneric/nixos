web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.karakeep;
  mount     = "/run/karakeep-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "karakeep";
      inherit zone mount;
    })
  ];

  options.networking.karakeep.https = lib.mkEnableOption "HTTPS for Karakeep";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@karakeep.service; then
        ${systemctl} --machine=karakeep restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@karakeep.service"
    ];

    containers.karakeep.config = {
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