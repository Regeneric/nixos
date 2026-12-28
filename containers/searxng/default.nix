{ config, lib, ... }:

# Host address     : 172.20.54.1
# Container address: 172.20.54.2
# Autostart        : Yes

let
  cfg         = config.networking.searxng;
  hostAddress = config.containers.searxng.hostAddress;

  searchix = if config.networking.searchix.enable
    then import ../searchix/web.nix config.networking.searchix
    else null;
in
{
  imports = [
    (import ../runtime.nix "searxng")
    (import ../networking.nix "searxng")
    (import ../firewall.nix "searxng")

    ./firewall.nix
    ./https.nix
    ./nginx.nix
    ./secrets.nix
  ];

  options.networking.searxng.enable = lib.mkEnableOption "Local SearXNG container";

  config = lib.mkIf cfg.enable {
    containers.searxng = {
      hostAddress  = lib.mkDefault "172.20.54.1";
      localAddress = lib.mkDefault "172.20.54.2";

      config = {
        imports = [
          ../logs.nix
          (import ./engines.nix searchix)
          ./logs.nix
          ./searxng.nix
        ];

        networking.nameservers = [ hostAddress ];

        networking.hosts = lib.optionalAttrs (searchix != null) {
          ${config.containers.searchix.localAddress} = [ searchix.domain ];
        };
      };
    };
  };
}