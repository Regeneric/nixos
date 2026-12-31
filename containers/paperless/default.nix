{ config, lib, ... }:

let
  cfg = config.networking.paperless;
  net = config.containers.paperless;
  web = import ./web.nix cfg;
  tags = builtins.attrValues cfg.obsidian.tags;
  tagEnv.HKK_VAULT_TAGS = builtins.toJSON tags;
in
{
  imports = [
    (import ../runtime.nix "paperless")
    (import ../networking.nix "paperless")
    (import ../firewall.nix "paperless")
    ./ai
    ./storage.nix
    ./secrets.nix
    ./firewall.nix
    (import ./https.nix web)
  ];

  options.networking.paperless = {
    enable = lib.mkEnableOption "Local Paperless-ngx container";
    https  = lib.mkEnableOption "HTTPS for Paperless-ngx";
    mount  = lib.mkOption {
      type = lib.types.pathWith { absolute = true; inStore = false; };
    };
    user = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Host user allowed to drop documents into the import directory.";
    };

    admin = {
      name  = lib.mkOption { type = lib.types.nonEmptyStr; };
      email = lib.mkOption { type = lib.types.nonEmptyStr; };
    };

    ocrLanguages = lib.mkOption {
      type    = lib.types.nonEmptyListOf lib.types.nonEmptyStr;
      default = [ "eng" ];
    };

    obsidian.tags = lib.mkOption {
      type = lib.types.attrsOf (lib.types.strMatching "[a-z0-9][a-z0-9_-]{0,127}");
      default = {};
      description = "Manual Paperless tag for each additional Obsidian vault.";
    };

    office.enable = lib.mkEnableOption "Office and EML support via Tika and Gotenberg";
  };

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = !(cfg.obsidian.tags ? personal)
        && lib.all (tag: !(lib.hasPrefix "ai-" tag)) tags;
      message = "Personal syncs all documents. Tags starting with ai- are reserved.";
    }];

    systemd.services."paperless-analyze@".environment = lib.mkIf cfg.ai.enable tagEnv;
    containers.paperless.config.systemd.services.paperless-scheduler.environment = tagEnv;

    networking.hosts.${net.localAddress} = [ web.domain ];

    containers.paperless = {
      hostAddress  = lib.mkDefault "172.20.62.1";
      localAddress = lib.mkDefault "172.20.62.2";

      config.imports = [
        ../logs.nix
        (import ./service.nix { inherit cfg web; })
        (import ./nginx.nix { inherit net web; })
      ];
    };
  };
}