{ config, lib, ... }:

let
  cfg     = config.networking.pihole;
  zone    = "itcrowd.net.pl";
  domain  = "dns.${zone}";
  address = config.containers.pihole.localAddress;
  certDir = config.security.acme.certs.${zone}.directory;
  mount   = "/run/pihole-acme";
in
{
  options.networking.pihole.https = lib.mkEnableOption "HTTPS for the admin panel connections.";

  config = lib.mkIf (cfg.enable && cfg.https) (lib.mkMerge [
    {
      networking.acme.${zone}.enable = lib.mkOverride 90 true;

      assertions = [
        {
          assertion = config.networking.acme.${zone}.enable;
          message   = "Pi-hole HTTPS requires ACME for ${zone}.";
        }
      ];
    }

    (lib.mkIf config.networking.acme.${zone}.enable {
      networking.hosts.${address} = [ domain ];

      security.acme.certs.${zone}.postRun = ''
        ${config.systemd.package}/bin/systemctl --machine=pihole restart pihole-ftl.service
      '';

      systemd.services."container@pihole" = {
        requires = [ "acme-${zone}.service" ];
        after    = [ "acme-${zone}.service" ];
      };

      containers.pihole = {
        bindMounts.${mount} = {
          hostPath   = certDir;
          isReadOnly = true;
        };

        config = {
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
    })
  ]);
}