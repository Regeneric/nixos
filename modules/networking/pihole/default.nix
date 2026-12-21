{ config, lib, ... }:

# Host address     : 172.20.53.1
# Container address: 172.20.53.2
# Pi-Hole FTL      : 172.20.53.2:53
# Unbound          : 127.0.0.1:5335 - inside container
# Upstream         : Cloudflare
# Transport        : DoT, TCP 853
# Autostart        : Yes

let
  cfg = config.networking.pihole;
in
{
  imports = [
    ./admin.nix
    ./captive-portal.nix
    ./https.nix
  ];

  options.networking.pihole = { 
    enable = lib.mkEnableOption "Local Pi-Hole container";
  };

  config = lib.mkIf cfg.enable {
    networking = {
      nat = {
        enable = lib.mkDefault true;

        internalInterfaces = [
          "ve-pihole"
        ];
      };

      networkmanager.unmanaged = [
        "interface-name:ve-pihole"
      ];

      firewall.filterForward = lib.mkDefault true;
    };

    containers.pihole = {
      autoStart      = lib.mkDefault true;
      privateNetwork = lib.mkDefault true;
      hostAddress    = lib.mkDefault "172.20.53.1";
      localAddress   = lib.mkDefault "172.20.53.2";

      extraFlags = lib.mkDefault [
        "--notify-ready=no"
      ];

      config = {
        imports = [
          ./lists.nix
          ./logs.nix
          ./pihole.nix
          ./unbound.nix
          ./whitelist.nix
        ];

        networking = {
          useHostResolvConf = false;
          nameservers       = [ "127.0.0.1" ];
          firewall.enable   = true;

          nftables = {
            enable = true;

            tables.hkk_pihole = {
              family  = "inet";
              content = builtins.readFile ./output.nft;
            };
          };
        };

        system.stateVersion = "26.11";
      };
    };
  };
}
