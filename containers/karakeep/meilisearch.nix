{
  services.karakeep.meilisearch.enable = true;

  services.meilisearch = {
    listenAddress = "127.0.0.1";
    masterKeyFile = "/run/karakeep-meili-key";
    settings.env  = "production";
  };

  systemd.services.karakeep-workers = {
    wants = [ "meilisearch.service" ];
    after = [ "meilisearch.service" ];
  };
}