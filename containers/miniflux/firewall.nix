{ config, lib, ... }:

let
  cfg       = config.networking.miniflux;
  container = config.containers.miniflux;
  port      = if cfg.https then "443" else "80";

  target = name:
    let
      web = import ../${name}/web.nix config.networking.${name};
      ip  = config.containers.${name}.localAddress;
    in "${ip} . ${toString web.port}";

  targets = lib.optional config.networking.rssbridge.enable (target "rssbridge")
    ++ lib.optional (cfg.changeio or false) (target "changeio");

  link = lib.optionalString (targets != []) (lib.replaceStrings
    [ "@targets@" "@nginxUid@" ]
    [ (lib.concatStringsSep ", " targets) (toString container.config.users.users.nginx.uid) ]
    (builtins.readFile ./feeds.nft)
  );

  save = lib.optionalString cfg.karakeep (lib.replaceStrings
    [ "@address@" ]
    [ config.containers.karakeep.localAddress ]
    (builtins.readFile ./karakeep.nft)
  );
in
{
  config = lib.mkIf cfg.enable {
    containers.miniflux.config.networking = {
      firewall = {
        allowPing = lib.mkDefault false;

        extraInputRules = lib.replaceStrings
          [ "@hostAddress@" "@localAddress@" "@port@" ]
          [ container.hostAddress container.localAddress port ]
          (builtins.readFile ./input.nft);
      };

      nftables.tables.hkk_miniflux = {
        family  = "inet";
        content = lib.replaceStrings
          [ "@hostAddress@" "@linkRules@" ]
          [ container.hostAddress (link + "\n" + save) ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}