{ config, lib, ... }:

let
  cfg      = config.networking.miniflux;
  keep     = config.networking.karakeep;
  web      = import ../karakeep/web.nix keep;
  endpoint = "https://${web.domain}/api/v1/bookmarks";
  key      = "/run/miniflux-karakeep-key";
  ip       = config.containers.karakeep.localAddress;
in
{
  options.networking.miniflux.karakeep = lib.mkOption {
    type     = lib.types.bool;
    readOnly = true;
    default  = cfg.enable && keep.enable && keep.https;
  };

  config = lib.mkIf cfg.enable {
    sops.secrets."karakeep/miniflux-api-key" = lib.mkIf cfg.karakeep {
      mode         = "0400";
      restartUnits = [ "container@miniflux.service" ];
    };

    containers.miniflux = {
      bindMounts.${key} = lib.mkIf cfg.karakeep {
        hostPath   = config.sops.secrets."karakeep/miniflux-api-key".path;
        isReadOnly = true;
      };

      config = { config, ... }: {
        networking.hosts = lib.mkIf cfg.karakeep {
          ${ip} = [ web.domain ];
        };

        services.miniflux.config.INTEGRATION_ALLOW_PRIVATE_NETWORKS =
          lib.mkIf cfg.karakeep 1;

        systemd.services.miniflux = {
          serviceConfig.LoadCredential =
            lib.optional cfg.karakeep "karakeep:${key}";

          postStart = ''
            set -eu
            ${lib.optionalString cfg.karakeep ''test -s "$CREDENTIALS_DIRECTORY/karakeep"''}
            ${config.services.postgresql.package}/bin/psql -X -v ON_ERROR_STOP=1 "$DATABASE_URL" <<'SQL'
            \getenv login ADMIN_USERNAME
            ${if cfg.karakeep then ''
              \set token `cat "$CREDENTIALS_DIRECTORY/karakeep"`
              UPDATE integrations
              SET karakeep_enabled = true,
                  karakeep_url = '${endpoint}',
                  karakeep_tags = 'miniflux',
                  karakeep_api_key = :'token'
              WHERE user_id = (SELECT id FROM users WHERE username = :'login');
            '' else ''
              UPDATE integrations
              SET karakeep_enabled = false, karakeep_url = DEFAULT,
                  karakeep_tags = DEFAULT, karakeep_api_key = DEFAULT
              WHERE user_id = (SELECT id FROM users WHERE username = :'login')
                AND karakeep_url = '${endpoint}';
            ''}
            SQL
          '';
        };
      };
    };
  };
}