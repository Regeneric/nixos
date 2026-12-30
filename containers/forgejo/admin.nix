{ admin, web }:
{ config, lib, pkgs, ... }:

let
  app = config.services.forgejo;
in
{
  systemd.services.forgejo-admin = {
    description = "Initialize the Forgejo administrator and synchronize public keys";
    wantedBy = [ "multi-user.target" ];
    requires = [ "forgejo.service" ];
    after    = [ "forgejo.service" ];
    partOf   = [ "forgejo.service" ];
    path     = [ app.package pkgs.git pkgs.openssh ];

    environment = {
      HOME             = app.stateDir;
      USER             = app.user;
      FORGEJO_WORK_DIR = app.stateDir;
      FORGEJO_CUSTOM   = app.customDir;
      ADMIN_NAME       = admin.name;
      ADMIN_EMAIL      = admin.email;
      API_HOST         = web.address;
      API_PORT         = toString web.port;
      SSH_KEYS         = lib.concatStringsSep " " admin.sshKeys;
    };

    serviceConfig = {
      Type             = "oneshot";
      RemainAfterExit  = true;
      User             = app.user;
      Group            = app.group;
      WorkingDirectory = app.stateDir;
      UMask            = "0077";
      PrivateTmp       = true;
      ProtectHome      = true;
      NoNewPrivileges  = true;
      ExecStart        = "${pkgs.python3}/bin/python3 -IB ${./admin.py}";
      LoadCredential   = [ "password:/run/forgejo-password" ]
        ++ map (key: "ssh-${key}:/run/forgejo-ssh-${key}") admin.sshKeys;
    };
  };
}