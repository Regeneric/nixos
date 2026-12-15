{ lib, ... }:

{
  services.pihole-ftl.settings = {
    dns.queryLogging = lib.mkDefault false;

    database = {
      DBimport  = lib.mkDefault true;
      maxDBdays = lib.mkDefault 7;
    };
  };

  services.unbound.settings.server = {
    verbosity   = lib.mkDefault 1;
    log-queries = lib.mkDefault false;
    log-replies = lib.mkDefault false;
  };

  services.journald.settings.Journal = {
    SystemMaxUse    = lib.mkDefault "50M";
    RuntimeMaxUse   = lib.mkDefault "50M";
    MaxRetentionSec = lib.mkDefault "7day";
    MaxFileSec      = lib.mkDefault "1day";
    Compress        = lib.mkDefault true;
  };
}
