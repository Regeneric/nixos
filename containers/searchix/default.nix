{ config, lib, ... }:

# Host address     : 172.20.55.1
# Container address: 172.20.55.2
# Autostart        : Yes

let
  cfg         = config.networking.searchix;
  hostAddress = config.containers.searchix.hostAddress;
  web         = import ./web.nix cfg;

  clients = [ hostAddress ]
    ++ lib.optional (config.networking.searxng.enable or false)
      config.containers.searxng.localAddress;
in
{
  imports = [
    (import ../runtime.nix "searchix")
    (import ../networking.nix "searchix")
    (import ../firewall.nix "searchix")

    (import ./firewall.nix clients)
    (import ./https.nix web)
    (import ./nginx.nix { inherit web clients; })
  ];

  options.networking.searchix.enable = lib.mkEnableOption "Local Searchix container";

  config = lib.mkIf cfg.enable {
    containers.searchix = {
      hostAddress  = lib.mkDefault "172.20.55.1";
      localAddress = lib.mkDefault "172.20.55.2";

      config = {
        imports = [
          ../logs.nix
          ./logs.nix
          (import ./searchix.nix web)
        ];

        networking.nameservers = [ hostAddress ];
      };
    };
  };
}