{ config, lib, ... }:

let
  searxng  = config.networking.searxng.enable or false;

  searchix = config.networking.searchix.enable or false;
  port     = if config.networking.searchix.https then "443" else "80";

  miniflux = config.networking.miniflux.enable or false;

  linkRules = lib.optionalString (searxng && searchix) (
    lib.replaceStrings
      [ "@searxng@" "@searchix@" "@port@" ]
      [ config.containers.searxng.localAddress config.containers.searchix.localAddress port ]
      (builtins.readFile ./searxng-searchix.nft)
  );

  table = name: file: {
    family = lib.mkDefault "inet";

    content = lib.replaceStrings
      [ "@localAddress@" "@linkRules@" ]
      [ config.containers.${name}.localAddress linkRules ]
      (builtins.readFile file);
  };
in
{
  networking.nftables.tables = {
    hkk_searxng  = lib.mkIf searxng (table "searxng" ./searxng.nft);
    hkk_searchix = lib.mkIf searchix (table "searchix" ./searchix.nft);
    hkk_miniflux = lib.mkIf miniflux (table "miniflux" ./miniflux.nft);
  };
}