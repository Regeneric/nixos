{ config, lib, ... }:

let
  cfg = config.networking.changeio;
  net = config.containers.changeio;
  web = import ./web.nix cfg;

  rss    = cfg.miniflux.enable && config.networking.miniflux.enable && cfg.watches != {};
  client = if rss then config.containers.miniflux.localAddress else null;
in
{
  imports = [
    (import ../runtime.nix "changeio")
    (import ../networking.nix "changeio")
    (import ../firewall.nix "changeio")

    ./options.nix
    ./secrets.nix
    (import ./https.nix web)
    (import ./firewall.nix { inherit web client; })
    (import ./miniflux.nix { inherit web rss; })
  ];

  config = lib.mkIf cfg.enable {
    networking.hosts.${net.localAddress} = [ web.domain ];

    containers.changeio = {
      hostAddress  = lib.mkDefault "172.20.60.1";
      localAddress = lib.mkDefault "172.20.60.2";

      config = {
        imports = [
          ../logs.nix
          (import ./service.nix { inherit cfg web rss; })
          (import ./nginx.nix { inherit net web client; })
        ] ++ lib.optional cfg.browser.enable (import ./browser.nix cfg.browser);

        networking.nameservers = [ net.hostAddress ];
        systemd.services.nscd.environment.NSNCD_IGNORE_HOSTS = "true";
      };
    };
  };
}