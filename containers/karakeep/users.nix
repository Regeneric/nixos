{ config, lib, ... }:

let
  cfg = config.networking.karakeep;

  afterAdmin = {
    requires = [ "karakeep-admin.service" ];
    after    = [ "karakeep-admin.service" ];
  };
in
{
  options.networking.karakeep.admin = {
    name  = lib.mkOption { type = lib.types.nonEmptyStr; };
    email = lib.mkOption { type = lib.types.nonEmptyStr; };
  };

  config = lib.mkIf cfg.enable {
    containers.karakeep.config = { config, pkgs, ... }: {
      services.karakeep.extraEnvironment.DISABLE_SIGNUPS = "true";

      systemd.services = {
        karakeep-web     = afterAdmin;
        karakeep-workers = afterAdmin;

        karakeep-admin = {
          description = "Create the first Karakeep administrator";
          requires = [ "karakeep-init.service" ];
          after    = [ "karakeep-init.service" ];
          path     = [ pkgs.sqlite pkgs.curl pkgs.jq ];

          environment = {
            ADMIN_NAME                = cfg.admin.name;
            ADMIN_EMAIL               = cfg.admin.email;
            DATA_DIR                  = "/var/lib/karakeep";
            HOSTNAME                  = "127.0.0.1";
            PORT                      = "3001";
            NEXTAUTH_URL              = "http://127.0.0.1:3001";
            DISABLE_SIGNUPS           = "false";
            DISABLE_NEW_RELEASE_CHECK = "true";
          };

          serviceConfig = {
            Type              = "oneshot";
            RemainAfterExit   = true;
            User              = "karakeep";
            Group             = "karakeep";
            PrivateNetwork    = true;
            PrivateTmp        = true;
            TimeoutStartSec   = "90s";
            EnvironmentFile   = config.services.karakeep.environmentFile;
            LoadCredential    = "password:/run/karakeep-password";
          };

          script = ''
            set -euo pipefail

            users=$(sqlite3 -readonly -json "$DATA_DIR/db.db" 'SELECT email, role FROM "user";')
            if [[ -n "$users" ]]; then
              if ! jq -e 'any(.[]; .role == "admin" and .email == (env.ADMIN_EMAIL | ascii_downcase))' \
                <<< "$users" >/dev/null; then
                echo "Database already has users. Configured administrator not found. Skipping creation." >&2
              fi
              exit 0
            fi

            ${config.services.karakeep.package}/lib/karakeep/start-web &
            server=$!
            trap 'kill "$server" 2>/dev/null || true; wait "$server" || true' EXIT

            curl -fsS --retry 30 --retry-delay 1 --retry-connrefused \
              --max-time 3 "$NEXTAUTH_URL/api/health" >/dev/null

            jq -n --rawfile password "$CREDENTIALS_DIRECTORY/password" \
              '{name: env.ADMIN_NAME, email: env.ADMIN_EMAIL, password: $password}' |
              curl -fsS --max-time 15 -H "Origin: $NEXTAUTH_URL" \
                --json @- "$NEXTAUTH_URL/api/auth/sign-up/email" |
              jq -e '.user.role == "admin"' >/dev/null
          '';
        };
      };
    };
  };
}