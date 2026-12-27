{ config, lib, ... }:

let
  cfg         = config.networking.searxng;
  hostAddress = config.containers.searxng.hostAddress;
in
{
  imports = [
    ./firewall.nix
    ./https.nix
    ./nginx.nix
    ./secrets.nix
  ];

  options.networking.searxng.enable = lib.mkEnableOption "Local SearXNG container";

  config = lib.mkIf cfg.enable {
    networking = {
      nat = {
        enable = lib.mkDefault true;

        internalInterfaces = [
          "ve-searxng"
        ];
      };

      networkmanager.unmanaged = [
        "interface-name:ve-searxng"
      ];
    };

    containers.searxng = {
      autoStart      = lib.mkDefault true;
      privateNetwork = lib.mkDefault true;
      hostAddress    = lib.mkDefault "172.20.54.1";
      localAddress   = lib.mkDefault "172.20.54.2";

      extraFlags = lib.mkDefault [
        "--notify-ready=no"
      ];

      config = {
        imports = [
          ./engines.nix
          ./logs.nix
          ./searxng.nix
        ];

        networking = {
          useHostResolvConf = false;
          nameservers       = [ hostAddress ];
        };

        system.stateVersion = "26.11";
      };
    };
  };
}