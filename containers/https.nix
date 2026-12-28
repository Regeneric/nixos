{ name, zone, mount }:
{ config, lib, ... }:

let
  cfg  = config.networking.${name};
  acme = config.networking.acme.${zone}.enable;
in
{
  config = lib.mkIf (cfg.enable && cfg.https) {
    networking.acme.${zone}.enable = lib.mkOverride 90 true;

    assertions = [
      {
        assertion = acme;
        message   = "HTTPS for ${name} requires ACME for ${zone}.";
      }
    ];

    systemd.services."container@${name}" = lib.mkIf acme {
      requires = [ "acme-${zone}.service" ];
      after    = [ "acme-${zone}.service" ];
    };

    containers.${name}.bindMounts.${mount} = lib.mkIf acme {
      hostPath   = config.security.acme.certs.${zone}.directory;
      isReadOnly = true;
    };
  };
}