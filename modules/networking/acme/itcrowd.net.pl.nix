{ config, lib, ...}:

let
  zone = "itcrowd.net.pl";
  cfg  = config.networking.acme.${zone};
  cert = config.security.acme.certs.${zone};
in
{
  options.networking.acme.${zone}.enable = lib.mkEnableOption "Wildcard certificate for *.${zone}";

  config = lib.mkIf  cfg.enable {
    sops.secrets."cloudflare/itc-token" = {
      owner = "root";
      group = "root";
      mode  = "0400";
    };

    security.acme.certs.${zone} = {
      domain      = "*.${zone}";
      dnsProvider = lib.mkDefault "cloudflare";

      credentialFiles.CF_DNS_API_TOKEN_FILE = config.sops.secrets."cloudflare/itc-token".path;
    };

    systemd.services."acme-order-renew-${zone}".after = lib.optional config.sops.useSystemdActivation "sops-install-sercrets.service";

    assertions = [
      {
        assertion = cert.domain == "*.${zone}" && cert.extraDomainNames == [];
        message   = "The ITC certificate must contain only *.${zone}";
      }
    ];
  };
}
