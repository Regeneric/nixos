{ config, lib, pkgs, ... }:

let
  cfg = config.networking.pihole;

  python = pkgs.python3.withPackages (ps: [
    ps.dbus-next
  ]);

  portal    = "${python}/bin/python3 ${./captive-portal.py}";
  notify    = "${python}/bin/python3 ${./captive-portal-notify.py}";
  systemctl = "${config.systemd.package}/bin/systemctl";
  uri       = config.networking.networkmanager.settings.connectivity.uri;

  dependencies = [
    "NetworkManager.service"
    "systemd-resolved.service"
    "nftables.service"
  ];
in
{
  config = lib.mkIf (cfg.enable && config.networking.networkmanager.enable) {
    networking.networkmanager.settings.connectivity = {
      enabled  = lib.mkDefault true;
      uri      = lib.mkDefault "http://ping.archlinux.org/nm-check.txt";
      response = lib.mkDefault "NetworkManager is online";
      interval = lib.mkDefault 60;
      timeout  = lib.mkDefault 10;
    };

    systemd.services."hkk-portal@" = {
      description = "Temporary DHCP DNS for an approved Wi-Fi connection";

      after   = dependencies;
      bindsTo = dependencies;

      path = [
        pkgs.nftables
        config.systemd.package
      ];

      environment.LC_ALL = "C";

      serviceConfig = {
        Type            = "notify";
        NotifyAccess    = "all";
        ExecStart       = "${portal} start %i";
        ExecStopPost    = "${portal} stop %i";

        RuntimeMaxSec   = "5min";
        TimeoutStartSec = "45s";
        TimeoutStopSec  = "30s";
        Restart         = "no";

        ProtectSystem    = "full";
        ProtectHome      = true;
        NoNewPrivileges = true;
        PrivateTmp       = true;
      };
    };

    systemd.user.services.hkk-portal-notify = {
      description = "Wi-Fi captive portal notifications";

      wantedBy = [ "graphical-session.target" ];
      partOf   = [ "graphical-session.target" ];
      after    = [ "graphical-session-pre.target" ];

      path = [
        pkgs.libnotify
        pkgs.xdg-utils
        config.systemd.package
      ];

      script = ''
        ${pkgs.glib.bin}/bin/gdbus wait --session org.freedesktop.Notifications
        exec ${notify} ${./captive-portal.py} ${lib.escapeShellArg uri}
      '';

      serviceConfig = {
        Restart    = "on-failure";
        RestartSec = 5;
      };
    };

    system.userActivationScripts.hkk-portal-notify = ''
      if ${systemctl} --user is-active --quiet graphical-session.target; then
        ${systemctl} --user --no-block restart hkk-portal-notify.service
      fi
    '';
  };
}