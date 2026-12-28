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

  ipsecRules = lib.optionalString vpnEnabled (
    lib.replaceStrings
      [ "@dnsMark@" ]
      [ (toString dnsMark) ]
      (builtins.readFile ./ipsec.nft)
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
  networking.nftables.tables.hkk_dns = lib.mkIf (vpnEnabled || piholeEnabled) {
    family = lib.mkDefault "inet";

    content = lib.replaceStrings
      [ "@captivePortalRules@" "@ipsecRules@" "@piholeRules@" ]
      [ captivePortalRules ipsecRules piholeRules ]
      (builtins.readFile ./dns.nft);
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
  ];
}