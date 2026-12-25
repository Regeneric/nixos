{ config, lib, options, osConfig, ... }:

let
  shell = options.programs.caelestia.package.default;
  pam   = osConfig.security.pam.services;
in
{
  programs.caelestia = lib.mkIf config.programs.caelestia.enable {
    package = shell.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace modules/lock/Pam.qml \
          --replace-fail 'config: "passwd"' 'config: "caelestia"' \
          --replace-fail 'config: "fprint"' 'config: "caelestia-fingerprint"' \
          --replace-fail 'configDirectory: Quickshell.shellPath("assets/pam.d")' 'configDirectory: "/etc/pam.d"'
      '';
    });

    settings.lock = {
      enabled        = lib.mkDefault true;
      enableFprint   = lib.mkDefault (pam.caelestia-fingerprint.fprintAuth or false);
      enableFaceAuth = lib.mkDefault false;
    };
  };
}