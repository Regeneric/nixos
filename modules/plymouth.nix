{ config, lib, ... }:

{
  boot.plymouth = {
    enable = lib.mkDefault true;
    theme  = lib.mkDefault "breeze";
  };

  boot.kernelParams = lib.mkIf config.boot.plymouth.enable [
    "quiet"
  ];
}
