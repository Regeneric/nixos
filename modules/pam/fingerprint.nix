{ config, lib, ... }:

{
  config = lib.mkIf config.services.fprintd.enable {
    services.fprintd.enablePam = lib.mkDefault false;

    security.pam.services.kde-fingerprint = {
      fprintAuth = lib.mkDefault true;
      unixAuth   = lib.mkDefault false;
    };
  };
}
