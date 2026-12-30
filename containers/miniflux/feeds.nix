web:
{ config, lib, pkgs, ... }:

let
  cfg      = config.networking.miniflux;
  urls     = lib.concatMap builtins.attrValues (builtins.attrValues cfg.feeds);
  manifest = (pkgs.formats.json {}).generate "miniflux-feeds.json" cfg.feeds;
  unit     = "container@miniflux.service";
  changeio = cfg.changeio or false;

  waitFor = url: lib.concatStringsSep " " [
    "${lib.getExe pkgs.curl} --disable --fail --silent --show-error"
    "--noproxy * --retry 30 --retry-delay 1 --retry-all-errors"
    "--max-time 3 --retry-max-time 45 --output /dev/null"
    url
  ];
in
{
  options.networking.miniflux.feeds = lib.mkOption {
    type    = with lib.types; nullOr (attrsOf (attrsOf nonEmptyStr));
    default = null;
    description = "Categories mapping feed titles to URLs. Null disables synchronization.";
  };

  config = lib.mkIf (cfg.enable && cfg.feeds != null) {
    assertions = [{
      assertion = lib.length urls == lib.length (lib.unique urls);
      message   = "networking.miniflux.feeds contains duplicate URLs.";
    }];

    systemd.services.miniflux-feeds = {
      description = "Synchronize Miniflux subscriptions";
      wantedBy    = [ "multi-user.target" unit ];
      partOf      = [ unit ];
      after       = [ unit ] ++ lib.optional config.networking.rssbridge.enable "container@rssbridge.service";

      serviceConfig = {
        Type                     = "oneshot";
        RemainAfterExit          = true;
        Restart                  = "on-failure";
        RestartSec               = "60s";
        RestartPreventExitStatus = [ 77 ];

        DynamicUser        = true;
        StateDirectory     = "miniflux-feeds";
        StateDirectoryMode = "0700";
        IPAddressDeny      = "any";
        IPAddressAllow     = [ config.containers.miniflux.localAddress ]
          ++ lib.optional changeio config.containers.changeio.localAddress;
        EnvironmentFile    = config.sops.templates."miniflux.env".path;

        ExecStartPre = [ (waitFor "${web.baseURL}/healthcheck") ]
          ++ lib.optionals changeio (lib.mapAttrsToList
            (tag: _: waitFor cfg.feeds.ChangeDetection.${tag})
            config.networking.changeio.watches);

        ExecStart = "${pkgs.python3}/bin/python3 -I -B ${./sync.py} ${web.baseURL} ${manifest}";
      };
    };
  };
}