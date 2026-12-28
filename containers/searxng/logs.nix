{ config, lib, ... }:

let
  domain = config.services.searx.domain;
in
{
  services.searx.uwsgiConfig.disable-logging = lib.mkDefault true;

  services.nginx = {
    logError = lib.mkDefault "stderr error";

    virtualHosts.${domain}.extraConfig = ''
      access_log off;
    '';
  };

  services.journald.settings.Journal.Storage = lib.mkDefault "volatile";
}