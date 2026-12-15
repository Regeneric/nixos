{ config, lib, ... }:

{
  imports = [
    ./itcrowd.net.pl.nix
  ];

  config = lib.mkIf (lib.any (zone: zone.enable) (lib.attrValues config.networking.acme)) {
    security.acme.acceptTerms = lib.mkDefault true;
  };
}
