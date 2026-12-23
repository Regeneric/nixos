{ config, osConfig, lib, pkgs, ... }:

let
  applet = pkgs.callPackage ../../../../../packages/plasma-ipsec {};
in
{
  config = lib.mkIf (
    config.programs.plasma.enable && 
    osConfig.services.strongswan.enable
  ) {
    xdg.dataFile."plasma/plasmoids/org.hkk.ipsec".source = "${applet}/share/plasma/plasmoids/org.hkk.ipsec";
  };
}
