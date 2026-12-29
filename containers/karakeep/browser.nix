{ config, lib, ... }:

let
  browser = config.services.karakeep.browser;
  home    = "/run/karakeep-browser";
in
{
  services.karakeep.browser.enable = true;

  systemd.services.karakeep-browser = {
    script = lib.mkForce "";
    environment.HOME = home;

    serviceConfig = {
      ExecStart = lib.escapeShellArgs [
        browser.exe
        "--headless"
        "--disable-gpu"
        "--disable-dev-shm-usage"
        "--hide-scrollbars"
        "--remote-debugging-address=127.0.0.1"
        "--remote-debugging-port=${toString browser.port}"
        "--user-data-dir=${home}/profile"
      ];

      StateDirectory       = lib.mkForce [];
      CacheDirectory       = lib.mkForce [];
      RuntimeDirectory     = "karakeep-browser";
      RuntimeDirectoryMode = "0700";
      RestrictNamespaces   = lib.mkForce "user pid net";
      ProtectHome          = true;

      InaccessiblePaths = [
        "-/var/lib/karakeep"
        "-/var/lib/meilisearch"
        "-/run/karakeep.env"
        "-/run/karakeep-meili-key"
        "-/run/karakeep-acme"
        "-/nix/var/nix/daemon-socket"
      ];
    };
  };

  systemd.services.karakeep-workers = {
    wants = [ "karakeep-browser.service" ];
    after = [ "karakeep-browser.service" ];
  };
}