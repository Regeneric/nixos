{ config, lib, ... }:

let
  cfg         = config.networking.miniflux;
  hostAddress = config.containers.miniflux.hostAddress;
  web         = import ./web.nix cfg;
in
{
  imports = [
    (import ../runtime.nix "miniflux")
    (import ../networking.nix "miniflux")
    (import ../firewall.nix "miniflux")

    (import ./feeds.nix web)
    ./karakeep.nix
    ./firewall.nix
    (import ./https.nix web)
    (import ./nginx.nix web)
    ./rssbridge.nix
    ./secrets.nix
  ];

  options.networking.miniflux.enable = lib.mkEnableOption "Local Miniflux container";

  config = lib.mkIf cfg.enable {
    containers.miniflux = {
      hostAddress  = lib.mkDefault "172.20.56.1";
      localAddress = lib.mkDefault "172.20.56.2";

      config = {
        imports = [
          ../logs.nix
          ./logs.nix
          (import ./miniflux.nix web)
        ];

        networking.nameservers = [ hostAddress ];
      };
    };
  };
}