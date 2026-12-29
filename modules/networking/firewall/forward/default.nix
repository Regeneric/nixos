{ config, lib, ... }:

let
  enabled = name: config.networking.${name}.enable or false;
  address = name: config.containers.${name}.localAddress;

  link = from: to: file: lib.optionalString (enabled from && enabled to) (
    lib.replaceStrings
      [ "@${from}@" "@${to}@" "@port@" ]
      [ (address from) (address to) (if config.networking.${to}.https then "443" else "80") ]
      (builtins.readFile file)
  );

  search = link "searxng" "searchix" ./searxng-searchix.nft;
  feeds  = link "miniflux" "rssbridge" ./miniflux-rssbridge.nft;

  table = name: file: rules: lib.mkIf (enabled name) {
    family = lib.mkDefault "inet";
    content = lib.replaceStrings
      [ "@localAddress@" "@linkRules@" ]
      [ (address name) rules ]
      (builtins.readFile file);
  };
in
{
  networking.nftables.tables = {
    hkk_searxng   = table "searxng" ./searxng.nft search;
    hkk_searchix  = table "searchix" ./searchix.nft search;
    hkk_miniflux  = table "miniflux" ./miniflux.nft feeds;
    hkk_rssbridge = table "rssbridge" ./rssbridge.nft feeds;
  };
}