{ config, lib, ... }:

let
  service   = config.security.pam.services.caelestia;
  pam       = config.security.pam.package;
  unixOrder = service.rules.auth.unix.order;

  faillock = "${pam}/lib/security/pam_faillock.so";
in
{
  security.pam.services.caelestia.rules.auth = lib.mkIf service.unixAuth {
    preauth = {
      order      = unixOrder - 1;
      control    = "requisite";
      modulePath = faillock;
      args       = [ "preauth" ];
    };

    unix.control = lib.mkForce "[success=1 default=bad]";

    authfail = {
      order      = unixOrder + 1;
      control    = "[default=die]";
      modulePath = faillock;
      args       = [ "authfail" ];
    };

    authsucc = {
      order      = unixOrder + 2;
      control    = if service.u2f.enable then "requisite" else "sufficient";
      modulePath = faillock;
      args       = [ "authsucc" ];
    };
  };

  security.pam.services.caelestia-fingerprint = lib.mkIf config.services.fprintd.enable {
    rules.auth.fprintd.settings.max-tries = 1;
  };
}