{ lib, ... }:

{
  services.nginx = {
    logError         = lib.mkDefault "stderr error";
    appendHttpConfig = "access_log off;";
  };

  services.journald.settings.Journal.Storage = lib.mkDefault "volatile";
}