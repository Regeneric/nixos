{ cfg, web, rss }:
{ lib, pkgs, ... }:

let
  manifest = (pkgs.formats.json {}).generate "watches.json" {
    inherit (cfg) watches;
    inherit (web) baseURL;
    inherit rss;
  };
  run = mode: "${pkgs.python3}/bin/python3 -I -B ${./sync.py} ${manifest} ${mode}";
  job = mode: {
    Type             = "oneshot";
    User             = "changedetection-io";
    Group            = "changedetection-io";
    WorkingDirectory = "/var/lib/changedetection-io";
    ExecStart        = run mode;
    UMask            = "0022";
    PrivateTmp       = true;
    ProtectSystem    = "strict";
    ProtectHome      = true;
    ReadWritePaths   = [ "/var/lib/changedetection-io" ] ++ lib.optional rss "/run/changeio-rss";
  };
in
{
  services.changedetection-io = {
    enable        = true;
    listenAddress = "127.0.0.1";
    inherit (web) baseURL;
    behindProxy     = true;
    environmentFile = "/run/changeio.env";
    package = pkgs.changedetection-io.overridePythonAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace changedetectionio/__init__.py \
          --replace-fail 'include_default_watches = True' 'include_default_watches = False'
      '';
    });
  };

  services.journald.settings.Journal.Storage = "volatile";
  systemd.services.changedetection-io.serviceConfig.LogFilterPatterns = "~[?&]token=";
  systemd.services.changedetection-io.environment = {
    DEFAULT_FETCH_BACKEND = "html_requests";
    DISABLE_VERSION_CHECK = "true";
    LOGGER_LEVEL          = "WARNING";
  };

  systemd.tmpfiles.rules = lib.optional rss "d /run/changeio-rss 0750 changedetection-io nginx -";

  systemd.services.changeio-sync = {
    wantedBy = [ "multi-user.target" ];
    after    = [ "changedetection-io.service" ];
    requires = [ "changedetection-io.service" ];
    partOf   = [ "changedetection-io.service" ];
    serviceConfig = job "sync" // {
      RemainAfterExit = true;
      Restart         = "on-failure";
      RestartSec      = "30s";
    };
  };

  systemd.services.changeio-rss = lib.mkIf rss {
    after         = [ "changeio-sync.service" ];
    requires      = [ "changeio-sync.service" ];
    serviceConfig = job "rss";
  };

  systemd.timers.changeio-rss = lib.mkIf rss {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec       = "2min";
      OnUnitActiveSec = "2min";
    };
  };
}