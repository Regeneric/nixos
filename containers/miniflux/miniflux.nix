web:

{
  imports = [
    (import ../postgresql.nix "miniflux")
  ];

  services.miniflux = {
    enable                = true;
    createDatabaseLocally = true;
    adminCredentialsFile  = "/run/miniflux.env";

    config = {
      LISTEN_ADDR = "${web.address}:${toString web.port}";
      BASE_URL    = web.baseURL;
      HTTPS       = if web.scheme == "https" then 1 else 0;
    };
  };
}