web:

{
  services.forgejo = {
    enable = true;
    database.type = "sqlite3";

    settings = {
      server = {
        DOMAIN       = web.domain;
        ROOT_URL     = "${web.baseURL}/";
        HTTP_ADDR    = web.address;
        HTTP_PORT    = web.port;
        OFFLINE_MODE = true;

        DISABLE_SSH             = false;
        START_SSH_SERVER        = true;
        BUILTIN_SSH_SERVER_USER = "git";
        SSH_DOMAIN              = web.domain;
        SSH_PORT                = 22;
        SSH_LISTEN_HOST         = web.address;
        SSH_LISTEN_PORT         = web.sshPort;
      };

      service = {
        DISABLE_REGISTRATION = true;
        REQUIRE_SIGNIN_VIEW  = true;
      };

      repository = {
        FORCE_PRIVATE      = true;
        DISABLE_MIGRATIONS = true;
        USE_COMPAT_SSH_URI = false;
      };

      actions.ENABLED          = false;
      packages.ENABLED         = false;
      picture.DISABLE_GRAVATAR = true;
      session.COOKIE_SECURE    = web.scheme == "https";
    };
  };
}