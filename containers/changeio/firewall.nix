{ web, client }:
{ config, lib, ... }:

let
  cfg     = config.networking.changeio;
  net     = config.containers.changeio;
  clients = [ net.hostAddress ] ++ lib.optional (client != null) client;

  groups  = net.config.users.groups;
  app     = toString groups.changedetection-io.gid;
  chrome  = toString groups.changeio-chromium.gid;
  proxy   = toString groups.changeio-forward.gid;
  nginx   = toString net.config.users.users.nginx.uid;

  browserRules = lib.optionalString cfg.browser.enable (
    if cfg.browser.onDemand then ''
      oifname "lo" ip daddr 127.0.0.1 meta skgid ${app} tcp dport 9223 accept
      oifname "lo" ip daddr 127.0.0.1 meta skgid ${proxy} tcp dport 9222 accept
    '' else ''
      oifname "lo" ip daddr 127.0.0.1 meta skgid ${app} tcp dport 9222 accept
    ''
  );

  outbound = lib.concatStringsSep ", " ([ app ] ++ lib.optional cfg.browser.enable chrome);
in
{
  config = lib.mkIf cfg.enable {
    containers.changeio.config = {
      users.groups = {
        changedetection-io.gid = 950;
        changeio-chromium.gid  = 951;
        changeio-forward.gid   = 952;
      };

      networking.firewall = {
        allowPing = false;
        extraInputRules = lib.replaceStrings
          [ "@clients@" "@localAddress@" "@port@" ]
          [ (lib.concatStringsSep ", " clients) net.localAddress (toString web.port) ]
          (builtins.readFile ./input.nft);
      };

      networking.nftables.tables.hkk_changeio = {
        family = "inet";
        content = lib.replaceStrings
          [ "@dns@" "@nginx@" "@app@" "@outbound@" "@browserRules@" ]
          [ net.hostAddress nginx app outbound browserRules ]
          (builtins.readFile ./output.nft);
      };
    };
  };
}