{ config, lib, options, osConfig, ... }:

let
  shell      = options.programs.caelestia.package.default;
  fullCharge = osConfig.systemd.services.hkk-charge-full.enable or false;
in
{
  programs.caelestia = lib.mkIf config.programs.caelestia.enable {
    package = shell.overrideAttrs (old: {
      patches = (old.patches or [])
        ++ [ ../../../../../patches/caelestia-fprint-resume.patch ]
        ++ lib.optional fullCharge ../../../../../patches/caelestia-charge-full.patch;

      postPatch = (old.postPatch or "") + ''
        substituteInPlace modules/lock/Pam.qml \
          --replace-fail 'config: "passwd"' 'config: "caelestia"' \
          --replace-fail 'config: "fprint"' 'config: "caelestia-fingerprint"' \
          --replace-fail 'configDirectory: Quickshell.shellPath("assets/pam.d")' 'configDirectory: "/etc/pam.d"'
      '';
    });
  };
}