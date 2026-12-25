{ config, lib, pkgs, ... }:

{
  options.hkk.desktop.terminal = lib.mkOption {
    type = lib.types.enum [ "foot" ];
  };

  config = lib.mkIf (config.hkk.desktop.terminal == "foot") {
    environment.systemPackages = [ pkgs.foot ];
  };
}