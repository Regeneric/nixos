{ lib, ... }:

{
  services.journald.settings.Journal = {
    Storage  = lib.mkDefault "persistent";
    Compress = lib.mkDefault true;

    SystemMaxUse      = lib.mkDefault "1G";
    SystemMaxFileSize = lib.mkDefault "64M";
    RuntimeMaxUse     = lib.mkDefault "128M";

    MaxRetentionSec = lib.mkDefault "30day";
    MaxFileSec      = lib.mkDefault "1day";
  };
}
