{ lib, ... }:

{
  systemd.coredump = {
    enable = lib.mkDefault true;

    settings.Coredump = {
      Storage         = lib.mkDefault "external";
      Compress        = lib.mkDefault true;
      ProcessSizeMax  = lib.mkDefault "256M";
      ExternalSizeMax = lib.mkDefault "256M";
      MaxUse          = lib.mkDefault "1G";
    };
  };
}
