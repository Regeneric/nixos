{ config, lib, ... }:

let
  vpnEnabled    = config.services.strongswan.enable && config.services.resolved.enable;
  secret        = key: config.sops.placeholder."vpn/dns/${key}";

  piholeEnabled = config.networking.pihole.enable;
  piholeAddress = config.containers.pihole.localAddress;

  clients   = import ./containers.nix { inherit config lib; };
  listeners = map (client: client.hostAddress) (lib.attrValues clients);
in
{
  networking.networkmanager = lib.mkIf piholeEnabled {
    dns = lib.mkForce "none";
    settings.main.systemd-resolved = lib.mkDefault false;
  };

  services.resolved = {
    enable = lib.mkDefault true;

    settings.Resolve = {
      DNS                = lib.mkIf piholeEnabled (lib.mkDefault [ piholeAddress ]);
      Domains            = lib.mkIf piholeEnabled (lib.mkDefault [ "~." ]);
      Cache              = lib.mkDefault true;
      CacheFromLocalhost = lib.mkDefault false;
      DNSSEC             = lib.mkDefault false;
      DNSOverTLS         = lib.mkDefault false;
      LLMNR              = lib.mkDefault false;
      MulticastDNS       = lib.mkDefault "resolve";
      DNSStubListener    = lib.mkDefault true;
      ReadEtcHosts       = lib.mkDefault true;
      FallbackDNS        = lib.mkDefault (if piholeEnabled then "" else "1.1.1.1");

      DNSStubListenerExtra = lib.mkIf (listeners != []) listeners;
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
      group = "root";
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

  assertions = [
    {
      assertion = listeners == [] || config.services.resolved.enable;
      message   = "Container DNS requires systemd-resolved on the host.";
    }
  ];
}