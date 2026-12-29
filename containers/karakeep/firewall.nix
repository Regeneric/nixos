web:
{ config, lib, ... }:

let
  cfg       = config.networking.karakeep;
  container = config.containers.karakeep;
  services  = container.config.services;
  groups    = container.config.users.groups;
  port      = if cfg.https then "443" else "80";
  clients   = [ container.hostAddress ]
    ++ lib.optional config.networking.miniflux.karakeep
      config.containers.miniflux.localAddress;
in
{
  config = lib.mkIf cfg.enable {
    containers.karakeep.config = {
      users.groups = {
        karakeep.gid          = lib.mkDefault 950;
        karakeep-worker.gid   = lib.mkDefault 951;
        karakeep-chromium.gid = lib.mkDefault 952;
      };

      systemd.services = {
        karakeep-workers.serviceConfig.Group = lib.mkForce "karakeep-worker";
        karakeep-browser.serviceConfig.Group = "karakeep-chromium";
      };

      networking.firewall = {
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@clients@" "@localAddress@" "@port@" ]
          [ (lib.concatStringsSep ", " clients) container.localAddress port ]
          (builtins.readFile ./input.nft);
      };

      networking.nftables.tables.hkk_karakeep = {
        family  = "inet";
        content = lib.replaceStrings
          [
            "@dnsAddress@" "@webPort@" "@meiliPort@" "@browserPort@"
            "@nginxUid@" "@webGid@" "@workerGid@" "@browserGid@"
          ]
          [
            container.hostAddress
            (toString web.port)
            (toString services.meilisearch.listenPort)
            (toString container.config.services.karakeep.browser.port)
            (toString container.config.users.users.nginx.uid)
            (toString groups.karakeep.gid)
            (toString groups.karakeep-worker.gid)
            (toString groups.karakeep-chromium.gid)
          ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}