{ config, lib, ... }:

let
  delegates = config.services.resolved.dnsDelegates;
  dnsMark   = delegates.conpeek.Delegate.FirewallMark;

  vpnEnabled =
    config.services.strongswan.enable &&
    config.services.resolved.enable   &&
    delegates ? conpeek;

  piholeEnabled = config.networking.pihole.enable;
  piholeAddress = config.containers.pihole.localAddress;

  searxngEnabled = config.networking.searxng.enable or false;
  searxng        = config.containers.searxng;

  searxngRules = file: lib.replaceStrings
    [ "@localAddress@" "@hostAddress@" ]
    [ searxng.localAddress searxng.hostAddress ]
    (builtins.readFile file);

  ipsecRules = lib.optionalString vpnEnabled (
    lib.replaceStrings
      [ "@dnsMark@" ]
      [ (toString dnsMark) ]
      (builtins.readFile ./ipsec-dns.nft)
  );

  piholeRules = lib.optionalString piholeEnabled (
    lib.replaceStrings
      [ "@piholeAddress@" ]
      [ piholeAddress ]
      (builtins.readFile ./pihole.nft)
  );

  captivePortalRules = lib.optionalString piholeEnabled (
    builtins.readFile ./captive-portal.nft
  );
in
{
  networking.firewall.enable       = lib.mkDefault true;
  networking.nftables.enable       = lib.mkDefault true;
  networking.nftables.checkRuleset = lib.mkDefault false;

  networking.firewall.filterForward   = lib.mkIf searxngEnabled (lib.mkDefault true);
  networking.firewall.extraInputRules = lib.mkIf searxngEnabled (searxngRules ./searxng-input.nft);

  networking.nftables.tables = {
    hkk_dns = lib.mkIf (vpnEnabled || piholeEnabled) {
      family = lib.mkDefault "inet";

      content = lib.replaceStrings
        [ "@captivePortalRules@" "@ipsecRules@" "@piholeRules@" ]
        [ captivePortalRules ipsecRules piholeRules ]
        (builtins.readFile ./dns.nft);
    };

    hkk_searxng = lib.mkIf searxngEnabled {
      family  = lib.mkDefault "inet";
      content = searxngRules ./searxng-forward.nft;
    };
  };

  assertions = [
    {
      assertion = !vpnEnabled || config.networking.nftables.enable;
      message   = "IPsec split DNS requires nftables.";
    }
    {
      assertion = !piholeEnabled || config.networking.nftables.enable;
      message   = "Local Pi-hole requires nftables.";
    }
    {
      assertion = !searxngEnabled || (config.networking.firewall.enable && config.networking.nftables.enable);
      message   = "SearXNG requires the host firewall and nftables.";
    }
  ];
}