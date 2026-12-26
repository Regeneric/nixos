{ config, lib, osConfig, ... }:

let
  pam = osConfig.security.pam.services;
in
{
  programs.caelestia = lib.mkIf config.programs.caelestia.enable {
    settings.lock = {
      enabled        = lib.mkDefault true;
      enableFprint   = lib.mkDefault (pam.caelestia-fingerprint.fprintAuth or false);
      enableFaceAuth = lib.mkDefault false;
    };
  };
}