{ config, lib, ... }:

{
  config = lib.mkIf config.services.fprintd.enable {
    services.fprintd.enablePam = lib.mkDefault false;

    security.pam.services.kde-fingerprint = {
      fprintAuth = lib.mkForce (config.hkk.pam.kde.primary == "fingerprint");
      unixAuth   = lib.mkForce false;
      u2f.enable = lib.mkForce false;
    };
  };
}
