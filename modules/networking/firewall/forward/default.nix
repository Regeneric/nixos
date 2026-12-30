{ config, lib, ... }:

let
  enabled = name: config.networking.${name}.enable or false;
  address = name: config.containers.${name}.localAddress;

  link = from: to: file:
    let
      src  = address from;
      dst  = address to;
      port = if config.networking.${to}.https then "443" else "80";
    in
    {
      inherit from to;

      forward = lib.replaceStrings
        [ "@${from}@" "@${to}@" "@port@" ]
        [ src dst port ]
        (builtins.readFile file);

      postrouting = lib.replaceStrings
        [ "@in@" "@out@" "@source@" "@destination@" "@port@" ]
        [ "ve-${from}" "ve-${to}" src dst port ]
        (builtins.readFile ../postrouting/link.nft);
    };

  links = lib.filter (l: enabled l.from && enabled l.to) ([
    (link "searxng" "searchix" ./searxng-searchix.nft)
    (link "miniflux" "rssbridge" ./miniflux-rssbridge.nft)
  ] ++ lib.optional config.networking.miniflux.changeio
    (link "miniflux" "changeio" ./miniflux-changeio.nft)
    ++ lib.optional config.networking.miniflux.karakeep
    (link "miniflux" "karakeep" ./miniflux-karakeep.nft));

  rules = name: lib.concatMapStringsSep "\n" (l: l.forward)
    (lib.filter (l: l.from == name || l.to == name) links);

  table = name: file: lib.mkIf (enabled name) {
    family = lib.mkDefault "inet";
    content = lib.replaceStrings
      [ "@localAddress@" "@linkRules@" ]
      [ (address name) (rules name) ]
      (builtins.readFile file);
  };

  exceptions = lib.concatMapStringsSep "\n    "
    (l: lib.removeSuffix "\n" l.postrouting) links;
in
{
  networking.nftables.tables = {
    nixos-nat = lib.mkIf (links != []) {
      content = lib.mkBefore (lib.replaceStrings
        [ "@linkRules@" ] [ exceptions ]
        (builtins.readFile ../postrouting/containers.nft)
      );
    };

    hkk_searxng   = table "searxng"   ./searxng.nft;
    hkk_searchix  = table "searchix"  ./searchix.nft;
    hkk_miniflux  = table "miniflux"  ./miniflux.nft;
    hkk_rssbridge = table "rssbridge" ./rssbridge.nft;
    hkk_changeio  = table "changeio"  ./changeio.nft;
    hkk_karakeep  = table "karakeep"  ./karakeep.nft;
  };
}