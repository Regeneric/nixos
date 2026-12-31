{ config, lib, ... }:

let
  cfg  = config.networking.paperless;
  app  = config.containers.paperless.config.services.paperless;
  file = "/run/paperless-password";
  token = "/run/paperless-obsidian";
  aiToken = "/run/paperless-ai";
in
{
  options.networking.paperless.obsidian.enable =
    lib.mkEnableOption "Paperless Sync for the Personal vault";

  config = lib.mkIf cfg.enable {
    sops.secrets."paperless/password" = {
      sopsFile     = ../../secrets/common.yaml;
      mode         = "0400";
      restartUnits = [ "container@paperless.service" ];
    };

    sops.secrets."paperless/obsidian-token" = lib.mkIf cfg.obsidian.enable {
      owner        = cfg.user;
      mode         = "0400";
      restartUnits = [ "container@paperless.service" ];
    };

    sops.secrets."paperless/ai-token" = lib.mkIf cfg.ai.enable {
      mode         = "0400";
      restartUnits = [ "container@paperless.service" ];
    };

    systemd.services."container@paperless".after =
      lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";

    containers.paperless = {
      bindMounts.${file} = {
        hostPath   = config.sops.secrets."paperless/password".path;
        isReadOnly = true;
      };

      bindMounts.${token} = lib.mkIf cfg.obsidian.enable {
        hostPath   = config.sops.secrets."paperless/obsidian-token".path;
        isReadOnly = true;
      };

      bindMounts.${aiToken} = lib.mkIf cfg.ai.enable {
        hostPath   = config.sops.secrets."paperless/ai-token".path;
        isReadOnly = true;
      };

      config.systemd.services.paperless-scheduler = {
        serviceConfig.LoadCredential = lib.mkForce (
          [ "admin-password:${file}" ]
          ++ lib.optional cfg.obsidian.enable "obsidian-token:${token}"
          ++ lib.optional cfg.ai.enable "ai-token:${aiToken}"
        );

        # Run after migrations without storing the password in superuser-state.
        preStart = lib.mkAfter ''
          (
            PAPERLESS_ADMIN_PASSWORD=$(cat "$CREDENTIALS_DIRECTORY/admin-password")
            test -n "$PAPERLESS_ADMIN_PASSWORD"
            export PAPERLESS_ADMIN_PASSWORD
            export PAPERLESS_ADMIN_USER=${lib.escapeShellArg cfg.admin.name}
            export PAPERLESS_ADMIN_MAIL=${lib.escapeShellArg cfg.admin.email}
            ${lib.getExe app.package} manage_superuser
          )
          HKK_OBSIDIAN_SYNC=${lib.boolToString cfg.obsidian.enable} \
            ${lib.getExe app.package} shell < ${./obsidian.py}
          HKK_AI_ENABLED=${lib.boolToString cfg.ai.enable} \
            ${lib.getExe app.package} shell < ${./ai/account.py}
        '';
      };
    };
  };
}