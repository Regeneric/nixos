database:
{ lib, ... }:

{
  services.postgresql.settings = {
    listen_addresses = lib.mkForce "";          # We want to use Unix Sockets only
    shared_buffers   = lib.mkDefault "32MB";    # We need small instances per container
  };

  services.postgresqlBackup = {
    enable      = true;
    databases   = [ database ];
    compression = "zstd";
    startAt     = "daily";
  };

  systemd.timers."postgresqlBackup-${database}".timerConfig.Persistent = true;
}