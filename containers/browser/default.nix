{ name, port, inaccessible, exe ? null }:
{ lib, pkgs, ... }:

let
  home     = "/run/${name}";
  chromium = if exe == null then "${pkgs.chromium}/bin/chromium" else exe;
in
{
  systemd.services.${name} = {
    environment.HOME = home;

    serviceConfig = {
      ExecStart = lib.escapeShellArgs [
        chromium
        "--headless"
        "--disable-gpu"
        "--disable-dev-shm-usage"
        "--hide-scrollbars"
        "--remote-debugging-address=127.0.0.1"
        "--remote-debugging-port=${toString port}"
        "--user-data-dir=${home}/profile"
      ];

      DynamicUser          = true;
      RuntimeDirectory     = name;
      RuntimeDirectoryMode = "0700";
      PrivateTmp           = true;
      PrivateDevices       = true;
      PrivateUsers         = true;
      ProtectHome          = true;
      ProtectSystem        = "strict";
      NoNewPrivileges      = true;
      RestrictNamespaces   = lib.mkForce "user pid net";
      InaccessiblePaths    = inaccessible ++ [ "-/nix/var/nix/daemon-socket" ];
    };
  };
}