{ config, lib, ... }:

let
  clients = import ../../containers.nix { inherit config lib; };

  containerDnsRule = name: client: lib.replaceStrings
    [ "@interface@" "@localAddress@" "@hostAddress@" ]
    [ "ve-${name}" client.localAddress client.hostAddress ]
    (builtins.readFile ./containers.nft);

  containerDnsRules = lib.concatStringsSep "\n" (
    lib.mapAttrsToList containerDnsRule clients
  );
in
{
  networking.firewall.extraInputRules = lib.concatStringsSep "\n" [
    containerDnsRules
  ];
}