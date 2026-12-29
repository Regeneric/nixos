{ web, clients }:
{ config, lib, ... }:

let
  cfg       = config.networking.rssbridge;
  container = config.containers.rssbridge;
in
{
  config = lib.mkIf cfg.enable {
    networking.hosts.${container.localAddress} = [ web.domain ];

    containers.rssbridge.config.services.nginx = {
      enable                   = true;
      recommendedOptimisation  = lib.mkDefault true;
      recommendedTlsSettings   = lib.mkDefault true;

      virtualHosts.${web.domain} = {
        listenAddresses = [ container.localAddress ];

        extraConfig =
          lib.concatMapStrings (ip: "allow ${ip};\n") clients
          + "deny all;";
      };
    };
  };
}