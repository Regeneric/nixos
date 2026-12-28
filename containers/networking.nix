name:
{ config, lib, ... }:

let
  interface = "ve-${name}";
in
{
  config = lib.mkIf config.networking.${name}.enable {
    networking.nat = {
      enable = lib.mkDefault true;
      internalInterfaces = [ interface ];
    };

    networking.networkmanager.unmanaged = [ "interface-name:${interface}" ];

    containers.${name} = {
      privateNetwork = lib.mkDefault true;
      config.networking.useHostResolvConf = false;
    };
  };
}