name:
{ config, lib, ... }:

{
  config = lib.mkIf config.networking.${name}.enable {
    containers.${name} = {
      autoStart  = lib.mkDefault true;
      extraFlags = lib.mkDefault [ "--notify-ready=no" ];

      config.system.stateVersion = "26.11";
    };
  };
}