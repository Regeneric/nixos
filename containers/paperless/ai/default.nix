{ config, lib, ... }:

let
  cfg = config.networking.paperless;
  ai  = cfg.ai;
  app = config.containers.paperless.config.services.paperless;

  mode =
    if !ai.enable then "disabled"
    else if ai.automatic then "automatic"
    else "manual";
in
{
  imports = [ ./codex.nix ./worker.nix ];

  options.networking.paperless.ai = {
    enable    = lib.mkEnableOption "Paperless AI analysis queue";
    automatic = lib.mkEnableOption "queue newly imported documents for AI analysis";

    triggerTag = lib.mkOption {
      type    = lib.types.strMatching "ai-[a-z0-9][a-z0-9-]{0,124}";
      default = "ai-analyze";
    };
  };

  config = lib.mkIf cfg.enable {
    containers.paperless.config.systemd.services.paperless-scheduler.preStart =
      lib.mkOrder 1600 ''
        HKK_AI_MODE=${mode} HKK_AI_TAG=${lib.escapeShellArg ai.triggerTag} \
          ${lib.getExe app.package} shell < ${./queue.py}
      '';
  };
}