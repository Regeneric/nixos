{ config, lib, ... }:

let
  clients = import ../containers.nix { inherit config lib; };
in
{
  imports = [
    ./input
    ./output
    ./forward
    ./postrouting
  ];

  networking.firewall.enable       = lib.mkDefault true;
  networking.nftables.enable       = lib.mkDefault true;
  networking.nftables.checkRuleset = lib.mkDefault false;

  assertions = lib.optional (clients != {}) {
    assertion = config.networking.firewall.enable && config.networking.nftables.enable;
    message   = "Container DNS requires the host firewall and nftables.";
  };
}