{ config, lib, ... }:

let
  cfg         = config.networking.rssbridge;
  hostAddress = config.containers.rssbridge.hostAddress;
  web         = import ./web.nix cfg;

  clients = [ hostAddress ]
    ++ lib.optional config.networking.miniflux.enable
      config.containers.miniflux.localAddress;
in
{
  imports = [
    (import ../runtime.nix "rssbridge")
    (import ../networking.nix "rssbridge")
    (import ../firewall.nix "rssbridge")

    (import ./firewall.nix { inherit web clients; })
    (import ./https.nix web)
    (import ./nginx.nix { inherit web clients; })
  ];

  options.networking.rssbridge.enable = lib.mkEnableOption "Local RSS-Bridge container";

  config = lib.mkIf cfg.enable {
    containers.rssbridge = {
      hostAddress  = lib.mkDefault "172.20.57.1";
      localAddress = lib.mkDefault "172.20.57.2";

      config = {
        imports = [
          ../logs.nix
          ./logs.nix
          (import ./rssbridge.nix web)
        ];

        networking.nameservers = [ hostAddress ];
      };
    };
  };
}