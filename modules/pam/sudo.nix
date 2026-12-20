{ config, lib, ... }:

let
  timeout = config.hkk.pam.sudo.timeout;
in
{
  options.hkk.pam.sudo.timeout = lib.mkOption {
    type = lib.types.nullOr lib.types.ints.unsigned;
    default = null;
    description = ''
      Sudo credential cache timeout in seconds.
      Zero disables caching. Null leaves the sudo default unchanged.
    '';
  };

  config = {
    hkk.pam.sudo.timeout = lib.mkIf config.security.pam.services.sudo.u2f.enable (lib.mkDefault 30);

    security.sudo.extraConfig = lib.mkIf (timeout != null) ''
      Defaults timestamp_timeout=${toString (timeout / 60.0)}
    '';
  };
}
