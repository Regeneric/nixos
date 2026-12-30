{ web, rss }:
{ config, lib, ... }:

let
  cfg  = config.networking.changeio;
  ip   = config.containers.changeio.localAddress;
  feed = tag: "${web.baseURL}/feeds/${builtins.hashString "sha256" tag}.xml";
in
{
  options.networking.miniflux.changeio = lib.mkOption {
    type     = lib.types.bool;
    readOnly = true;
    default  = cfg.enable && rss;
  };

  config = lib.mkIf config.networking.miniflux.changeio {
    networking.miniflux.feeds.ChangeDetection = lib.mapAttrs (tag: _: feed tag) cfg.watches;

    containers.miniflux.config = {
      networking.hosts.${ip} = [ web.domain ];
      services.miniflux.config.FETCHER_ALLOW_PRIVATE_NETWORKS = 1;
    };

    systemd.services.miniflux-feeds.after = [ "container@changeio.service" ];
  };
}