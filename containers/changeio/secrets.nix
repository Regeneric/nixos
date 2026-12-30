{ config, lib, pkgs, ... }:

let
  password = config.sops.secrets."changeio/password";
  envFile  = "/run/changeio/changeio.env";
in
{
  config = lib.mkIf config.networking.changeio.enable {
    sops.secrets."changeio/password" = {
      sopsFile     = ../../secrets/common.yaml;
      mode         = "0400";
      restartUnits = [ "container@changeio.service" ];
    };

    systemd.services."container@changeio" = {
      after = lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

      serviceConfig = {
        RuntimeDirectory     = [ "changeio" ];
        RuntimeDirectoryMode = "0700";
      };

      preStart = lib.mkAfter ''
        umask 077
        ${pkgs.python3}/bin/python3 -I -B -c '
        import base64, hashlib, secrets, sys
        password = sys.stdin.buffer.read()
        if not password.strip():
            raise SystemExit("Empty ChangeDetection password")
        salt = secrets.token_bytes(32)
        key = hashlib.pbkdf2_hmac("sha256", password, salt, 100000)
        print("SALTED_PASS=" + base64.b64encode(salt + key).decode())
        ' < "${password.path}" > "${envFile}"
      '';
    };

    containers.changeio.bindMounts."/run/changeio.env" = {
      hostPath   = envFile;
      isReadOnly = true;
    };
  };
}