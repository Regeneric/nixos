{ web, clients }:
{ config, lib, ... }:

let
  cfg       = config.networking.searchix;
  container = config.containers.searchix;
in
{
  config = lib.mkIf cfg.enable {
    networking.hosts.${container.localAddress} = [ web.domain ];

    containers.searchix.config.services.nginx = {
      enable                   = true;
      recommendedOptimisation  = lib.mkDefault true;
      recommendedProxySettings = lib.mkDefault true;
      recommendedTlsSettings   = lib.mkDefault true;

      virtualHosts.${web.domain} = {
        listenAddresses = [ container.localAddress ];

        locations."/".proxyPass = "http://${web.address}:${toString web.port}";

        extraConfig =
          lib.concatMapStrings (ip: "allow ${ip};\n") clients
          + "deny all;";
      };
    };
  };
}