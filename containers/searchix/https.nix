web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.searchix;
  mount     = "/run/searchix-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "searchix";
      inherit zone mount;
    })
  ];

  options.networking.searchix.https = lib.mkEnableOption "HTTPS for Searchix";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@searchix.service; then
        ${systemctl} --machine=searchix restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@searchix.service"
    ];

    containers.searchix.config = {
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