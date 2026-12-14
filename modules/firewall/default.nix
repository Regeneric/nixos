{ config, lib, ... }:

let
  delegates = config.services.resolved.dnsDelegates;
  dnsMark   = delegates.conpeek.Delegate.FirewallMark;

  vpnEnabled = 
    config.services.strongswan.enable &&
    config.services.resolved.enable   &&
    delegates ? conpeek;
in
{
  networking.firewall.enable       = lib.mkDefault true;
  networking.nftables.enable       = lib.mkDefault true;
  networking.nftables.checkRuleset = lib.mkDefault false;

  networking.nftables.tables = {
    hkk_dns = lib.mkIf vpnEnabled {
      family = lib.mkDefault "inet";

      content = lib.replaceStrings
        [ "@dnsMark@" ]
        [ (toString dnsMark) ]
        (builtins.readFile ./ipsec-dns.nft);
    };  
  };

  assertions = [
    {
      assertion = !vpnEnabled || config.networking.nftables.enable;
      message   = "IPSec split DNS requires nftables.";
    }
  ];
}
