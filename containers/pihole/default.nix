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
    (import ../runtime.nix "pihole")
    (import ../networking.nix "pihole")
    (import ../firewall.nix "pihole")

    ./admin.nix
    ./captive-portal.nix
    ./https.nix
  ];

  options.networking.pihole = {
    enable = lib.mkEnableOption "Local Pi-Hole container";
  };

  config = lib.mkIf cfg.enable {
    containers.pihole = {
      hostAddress  = lib.mkDefault "172.20.53.1";
      localAddress = lib.mkDefault "172.20.53.2";

      config = {
        imports = [
          ../logs.nix
          ./lists.nix
          ./logs.nix
          ./pihole.nix
          ./unbound.nix
          ./whitelist.nix
        ];

        networking = {
          nameservers = [ "127.0.0.1" ];

          nftables.tables.hkk_pihole = {
            family  = "inet";
            content = builtins.readFile ./output.nft;
          };
        };
      };
    };
  };
}