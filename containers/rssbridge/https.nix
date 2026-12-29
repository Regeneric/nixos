web:
{ config, lib, ... }:

let
  inherit (web) zone domain;

  cfg       = config.networking.rssbridge;
  mount     = "/run/rssbridge-acme";
  creds     = "/run/credentials/nginx.service";
  systemctl = "${config.systemd.package}/bin/systemctl";
in
{
  imports = [
    (import ../https.nix {
      name = "rssbridge";
      inherit zone mount;
    })
  ];

  options.networking.rssbridge.https = lib.mkEnableOption "HTTPS for RSS-Bridge";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    security.acme.certs.${zone}.postRun = lib.mkAfter ''
      if ${systemctl} is-active --quiet container@rssbridge.service; then
        ${systemctl} --machine=rssbridge restart nginx.service
      fi
    '';

    systemd.services."acme-order-renew-${zone}".after = [
      "container@rssbridge.service"
    ];

    containers.rssbridge.config = {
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