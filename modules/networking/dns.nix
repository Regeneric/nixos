{ config, lib, ... }:

let
  vpnEnabled = config.services.strongswan.enable && config.services.resolved.enable;
  secret     = key: config.sops.placeholder."vpn/dns/${key}";
in
{
  services.resolved = {
    enable = lib.mkDefault true;

    settings.Resolve = {
      Cache              = lib.mkDefault true;
      CacheFromLocalhost = lib.mkDefault false;
      DNSSEC             = lib.mkDefault false;
      DNSOverTLS         = lib.mkDefault false;
      LLMNR              = lib.mkDefault false;
      MulticastDNS       = lib.mkDefault "resolve";
      DNSStubListener    = lib.mkDefault true;
      ReadEtcHosts       = lib.mkDefault true;
      FallbackDNS        = lib.mkDefault "1.1.1.1";
    };

    dnsDelegates = lib.mkIf vpnEnabled {
      conpeek.Delegate = {
        DefaultRoute = lib.mkDefault false;
        FirewallMark = lib.mkDefault 53001;    
      };
    };
  };

  sops = lib.mkIf vpnEnabled {
    secrets = lib.genAttrs [
      "vpn/dns/servers"
      "vpn/dns/domains"
    ] (_: {
      sopsFile = ../../secrets/common.yaml;
      owner    = "root";
      group    = "root";
      mode     = "0400";
    });

    templates."conpeek-dns.conf" = {
      path  = "/run/systemd/dns-delegate.d/conpeek.dns-delegate.d/10-sops.conf";
      owner = "root";
      group = "systemd-resolve";
      mode  = "0440";

      reloadUnits = [ "systemd-resolved.service" ];

      content = ''
        [Delegate]
        DNS=${secret "servers"}
        Domains=${secret "domains"}
      '';
    };
  };

  systemd.services.systemd-resolved = lib.mkIf vpnEnabled {
    after = lib.optional config.sops.useSystemdActivation
      "sops-install-secrets.service";
  };
}
