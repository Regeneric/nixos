{ config, lib, ... }:

let
  cfg     = config.networking.pihole;
  zone    = "itcrowd.net.pl";
  domain  = "dns.${zone}";
  address = config.containers.pihole.localAddress;
  mount   = "/run/pihole-acme";
in
{
  imports = [
    (import ../https.nix {
      name = "pihole";
      inherit zone mount;
    })
  ];

  options.networking.pihole.https = lib.mkEnableOption "HTTPS for the admin panel connections.";

  config = lib.mkIf (cfg.enable && cfg.https && config.networking.acme.${zone}.enable) {
    networking.hosts.${address} = [ domain ];

    security.acme.certs.${zone}.postRun = ''
      ${config.systemd.package}/bin/systemctl --machine=pihole restart pihole-ftl.service
    '';

    containers.pihole.config = {
      services.pihole-web = {
        hostName = domain;
        ports    = [ "443s" ];
      };

      services.pihole-ftl.settings.webserver.tls = {
        cert     = lib.mkForce "/run/credentials/pihole-ftl.service/full.pem";
        validity = lib.mkDefault 0;
      };

      systemd.services.pihole-ftl.serviceConfig.LoadCredential = [
        "full.pem:${mount}/full.pem"
      ];
    };
  };
}