browser:
{ config, lib, pkgs, ... }:

let
  direct = "127.0.0.1:9222";
  proxy  = "127.0.0.1:9223";
  client = if browser.onDemand then proxy else direct;
  ready = ''
    ${lib.getExe pkgs.curl} -fsS --noproxy '*' --retry 20 --retry-delay 1 \
      --retry-connrefused --max-time 2 -o /dev/null http://${direct}/json/version
  '';
in
{
  imports = [
    (import ../browser {
      name = "changeio-browser";
      port = 9222;
      inaccessible = [
        "-/var/lib/changedetection-io"
        "-/run/changeio-acme"
        "-/run/changeio.env"
        "-/run/changeio-rss"
      ];
    })
  ];

  systemd.services.changedetection-io = {
    preStart = lib.mkIf (!browser.onDemand) ready;
    environment.PLAYWRIGHT_DRIVER_URL = "http://${client}";
    after = [ (if browser.onDemand then "changeio-proxy.socket" else "changeio-browser.service") ];
  };

  systemd.services.changeio-browser = {
    wantedBy = lib.optional (!browser.onDemand) "multi-user.target";
    unitConfig.StopWhenUnneeded = browser.onDemand;
    serviceConfig = {
      Group   = "changeio-chromium";
      Restart = "on-failure";
    };
  };

  systemd.sockets.changeio-proxy = lib.mkIf browser.onDemand {
    wantedBy = [ "sockets.target" ];
    socketConfig.ListenStream = proxy;
  };

  systemd.services.changeio-proxy = lib.mkIf browser.onDemand {
    preStart = ready;
    requires = [ "changeio-browser.service" ];
    after    = [ "changeio-browser.service" ];
    serviceConfig = {
      DynamicUser = true;
      Group       = "changeio-forward";
      ExecStart   = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd --exit-idle-time=${browser.idleTimeout} ${direct}";
    };
  };
}