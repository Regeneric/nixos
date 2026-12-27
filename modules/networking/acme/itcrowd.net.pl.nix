{ config, lib, ... }:

let
  zone = "itcrowd.net.pl";
  cfg  = config.networking.acme.${zone};
  cert = config.security.acme.certs.${zone};

  piholeEnabled = config.networking.pihole.enable;
  piholeAddress = config.containers.pihole.localAddress;
in
{
  options.networking.acme.${zone}.enable = lib.mkEnableOption "Wildcard certificate for *.${zone}";

  config = lib.mkIf cfg.enable {
    sops.secrets."cloudflare/itc-token" = {
      owner = "root";
      group = "root";
      mode  = "0400";
    };

    security.acme.certs.${zone} = {
      domain      = "*.${zone}";
      dnsProvider = lib.mkDefault "cloudflare";

      credentialFiles.CF_DNS_API_TOKEN_FILE = config.sops.secrets."cloudflare/itc-token".path;

      dnsResolver                      = lib.mkIf piholeEnabled (lib.mkDefault "${piholeAddress}:53");
      dnsAuthoritativePropagationCheck = lib.mkIf piholeEnabled (lib.mkDefault false);
      dnsRecursivePropagationCheck     = lib.mkIf piholeEnabled (lib.mkDefault true);
    };

    systemd.services."acme-order-renew-${zone}".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service"
      ++ lib.optional piholeEnabled "container@pihole.service";

    assertions = [
      {
        assertion = cert.domain == "*.${zone}" && cert.extraDomainNames == [];
        message   = "The ITC certificate must contain only *.${zone}";
      }
    ];
  };
}