{ config, lib, ... }:

let
  cfg = config.hkk.pam;

  mkFingerprint = policy: {
    fprintAuth = lib.mkForce (policy.primary == "fingerprint");
    unixAuth   = lib.mkForce false;
    u2f.enable = lib.mkForce false;
  };
in
{
  config = lib.mkIf config.services.fprintd.enable {
    services.fprintd.enablePam = lib.mkDefault false;

    security.pam.services = {
      kde-fingerprint       = mkFingerprint cfg.kde;
      caelestia-fingerprint = mkFingerprint cfg.caelestia;
    };
  };
}