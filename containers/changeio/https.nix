web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.changeio;
  mount     = "/run/changeio-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "changeio";
      inherit zone mount;
    })
  ];

  options.networking.changeio.https = lib.mkEnableOption "HTTPS for ChangeDetection.io";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@changeio.service; then
        ${systemctl} --machine=changeio restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@changeio.service"
    ];

    containers.changeio.config = {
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