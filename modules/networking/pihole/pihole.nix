{ lib, ... }:

{
  services.pihole-ftl = {
    enable                = lib.mkDefault true;
    openFirewallDNS       = lib.mkDefault true;
    openFirewallDHCP      = lib.mkDefault false;
    openFirewallWebserver = lib.mkDefault false;
    privacyLevel          = lib.mkDefault 0;

    settings = {
      dns = {
        interface     = lib.mkDefault "eth0";
        listeningMode = lib.mkDefault "SINGLE";
        dnssec        = lib.mkDefault false;

        upstreams = lib.mkDefault [
          "127.0.0.1#5335"
        ];
      };

      misc.readOnly = lib.mkDefault true;
    };

    lists = lib.mkDefault [
      {
        url         = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
        type        = "block";
        enabled     = true;
        description = "StevenBlack Unified Hosts";
      }
    ];
  };

  services.pihole-web = {
    enable = lib.mkDefault true;
    ports  = lib.mkDefault [ 80 ];
  };

  systemd.services.pihole-ftl = {
    after = [ "unbound.service" ];
    wants = [ "unbound.service" ];
  };
}
