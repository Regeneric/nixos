{ web, hostName, email }:
{ config, lib, pkgs, ... }:

let
  hub = config.services.beszel.hub;
  exe = "${hub.package}/bin/beszel-hub";
  systems = pkgs.writeText "beszel.yml" (builtins.toJSON {
    systems = [ {
      name = hostName;
      host = "/run/beszel-agent/agent.sock";
    } ];
  });

  init = pkgs.writeShellScript "beszel-init" ''
    set -eu
    install=${pkgs.coreutils}/bin/install
    "$install" -d -m 0700 beszel_data
    "$install" -m 0600 "$CREDENTIALS_DIRECTORY/hub.key" beszel_data/id_ed25519
    "$install" -m 0600 ${systems} beszel_data/config.yml

    password="$(${pkgs.coreutils}/bin/cat "$CREDENTIALS_DIRECTORY/password")"
    test -n "$password"
    export USER_EMAIL=${lib.escapeShellArg email}
    export USER_PASSWORD="$password"
    exec ${exe} migrate up
  '';
in
{
  services.beszel.hub = {
    enable = true;
    host   = web.address;
    port   = web.port;
    environment.APP_URL = web.baseURL;
  };

  systemd.services.beszel-hub.serviceConfig = {
    LoadCredential = [
      "hub.key:/run/beszel-key"
      "password:/run/beszel-password"
    ];
    
    ExecStartPre = lib.mkForce [
      "${init}"
      "${exe} migrate history-sync"
    ];
  };
}