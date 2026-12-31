{ config, lib, pkgs, ... }:

let
  cfg = config.networking.paperless;
  python = pkgs.python3.withPackages (p: [ p.jsonschema ]);
  analyzer = pkgs.writeShellScriptBin "paperless-analyze" ''
    exec ${python}/bin/python3 -I -B ${./analyze.py} \
      ${lib.getExe pkgs.codex} ${lib.escapeShellArg cfg.ai.model} "$@"
  '';
in
{
  options.networking.paperless.ai.model = lib.mkOption {
    type    = lib.types.nonEmptyStr;
    default = "gpt-6.2-astra";
  };

  config = lib.mkIf (cfg.enable && cfg.ai.enable) {
    users.groups.paperless-codex = {};
    users.users.paperless-codex = {
      isSystemUser = true;
      group        = "paperless-codex";
      home         = "/var/lib/paperless-codex";
      createHome   = true;
      homeMode     = "0700";
    };

    environment.systemPackages = [ analyzer ];
  };
}