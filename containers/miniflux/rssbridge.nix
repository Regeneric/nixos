{ config, lib, ... }:

let
  cfg = config.networking.rssbridge;
  web = import ../rssbridge/web.nix cfg;
  ip  = config.containers.rssbridge.localAddress;
in
{
  config = lib.mkIf (config.networking.miniflux.enable && cfg.enable) {
    containers.miniflux.config = {
      networking.hosts.${ip} = [ web.domain ];
      services.miniflux.config.FETCHER_ALLOW_PRIVATE_NETWORKS = 1;
    };
  };
}