{ config, lib, osConfig, ... }:

let
  pam = osConfig.security.pam.services;
in
{
  wayland.windowManager.hyprland.settings.config.misc.allow_session_lock_restore =
    lib.mkIf (config.wayland.windowManager.hyprland.enable && config.programs.caelestia.enable)
      (lib.mkDefault true);

  programs.caelestia = lib.mkIf config.programs.caelestia.enable {
    settings.lock = {
      enabled        = lib.mkDefault true;
      enableFprint   = lib.mkDefault (pam.caelestia-fingerprint.fprintAuth or false);
      enableFaceAuth = lib.mkDefault false;
    };
  };
}