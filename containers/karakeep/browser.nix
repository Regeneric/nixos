{ config, lib, ... }:

{
  imports = [
    (import ../browser {
      name = "karakeep-browser";
      inherit (config.services.karakeep.browser) port exe;
      inaccessible = [
        "-/var/lib/karakeep"
        "-/var/lib/meilisearch"
        "-/run/karakeep.env"
        "-/run/karakeep-meili-key"
        "-/run/karakeep-acme"
      ];
    })
  ];

  services.karakeep.browser.enable = true;

  systemd.services.karakeep-browser = {
    script = lib.mkForce "";
    serviceConfig = {
      StateDirectory = lib.mkForce [];
      CacheDirectory = lib.mkForce [];
    };
  };

  systemd.services.karakeep-workers = {
    wants = [ "karakeep-browser.service" ];
    after = [ "karakeep-browser.service" ];
  };
}