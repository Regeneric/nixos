{ lib, ... }:

{
  services.journald.settings.Journal = {
    RuntimeMaxUse   = lib.mkDefault "50M";
    MaxRetentionSec = lib.mkDefault "7day";
    MaxFileSec      = lib.mkDefault "1day";
    Compress        = lib.mkDefault true;
  };
}