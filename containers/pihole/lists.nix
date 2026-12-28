{ config, lib, ... }:

let
  cfg = config.services.pihole-ftl;
in
{
  services.pihole-ftl.lists = lib.mkDefault [
    {
      url         = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
      type        = "block";
      enabled     = true;
      description = "StevenBlack Unified Hosts";
    }
    {
      url         = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.txt";
      type        = "block";
      enabled     = true;
      description = "HaGeZi Multi PRO";
    }
    {
      url         = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/tif.txt";
      type        = "block";
      enabled     = true;
      description = "HaGeZi Threat Intelligence Feeds";
    }
    {
      url         = "https://hole.cert.pl/domains/v2/domains.txt";
      type        = "block";
      enabled     = true;
      description = "CERT Polska";
    }
  ];

  systemd.services.pihole-gravity = lib.mkIf cfg.enable {
    description = "Update Pi-hole Gravity database";

    after = [
      "network-online.target"
      "pihole-ftl.service"
      "pihole-ftl-setup.service"
    ];

    wants    = [ "network-online.target" ];
    requires = [ "pihole-ftl.service" ];

    serviceConfig = {
      Type           = "oneshot";
      User           = cfg.user;
      Group          = cfg.group;
      ExecStart      = "${lib.getExe cfg.piholePackage} -g";
      TimeoutStartSec = "15min";

      NoNewPrivileges = true;
      PrivateTmp      = true;
      ProtectHome     = true;
      ProtectSystem   = "strict";

      ReadWritePaths = [
        cfg.configDirectory
        cfg.stateDirectory
        cfg.logDirectory
      ];
    };
  };

  systemd.timers.pihole-gravity = lib.mkIf cfg.enable {
    description = "Periodically update Pi-hole Gravity database";

    wantedBy = [ "timers.target" ];

    timerConfig = {
      OnCalendar         = lib.mkDefault "*-*-* 00/6:00:00";
      RandomizedDelaySec = lib.mkDefault "15min";
      Persistent         = lib.mkDefault true;
      WakeSystem         = lib.mkDefault false;
    };
  };
}
