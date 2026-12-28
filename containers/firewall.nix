name:
{ config, lib, ... }:

{
  config = lib.mkIf config.networking.${name}.enable {
    networking.firewall.filterForward = lib.mkDefault true;

    containers.${name}.config.networking = {
      firewall.enable = true;
      nftables.enable = true;
    };
  };
}