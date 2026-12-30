{ config, lib, ... }:

let
  cfg = config.networking.forgejo;
  net = config.containers.forgejo;
  web = import ./web.nix cfg;
in
{
  imports = [
    (import ../runtime.nix "forgejo")
    (import ../networking.nix "forgejo")
    (import ../firewall.nix "forgejo")

    ./secrets.nix
    ./storage.nix
    ./firewall.nix
    (import ./token.nix web)
    (import ./https.nix web)
  ];

  options.networking.forgejo = {
    enable = lib.mkEnableOption "Local Forgejo server";
    https  = lib.mkEnableOption "HTTPS for Forgejo";

    mount = lib.mkOption {
      type = lib.types.pathWith { absolute = true; inStore = false; };
    };

    admin = {
      name  = lib.mkOption { type = lib.types.nonEmptyStr; };
      email = lib.mkOption { type = lib.types.nonEmptyStr; };

      sshKeys = lib.mkOption {
        type    = lib.types.listOf (lib.types.strMatching "[A-Za-z0-9_-]+");
        default = [];
      };
    };

    karakeep.enable = lib.mkEnableOption "Store Karakeep Git archives in Forgejo";
  };

  config = lib.mkIf cfg.enable {
    networking.hosts.${net.localAddress} = [ web.domain ];

    containers.forgejo = {
      hostAddress  = lib.mkDefault "172.20.61.1";
      localAddress = lib.mkDefault "172.20.61.2";

      config.services.forgejo.settings.repository.ENABLE_PUSH_CREATE_USER =
        cfg.karakeep.enable && config.networking.karakeep.enable
        && config.networking.karakeep.git.enable;

      config.imports = [
        ../logs.nix
        (import ./service.nix web)
        (import ./admin.nix { inherit web; inherit (cfg) admin; })
        (import ./nginx.nix { inherit net web; })
      ];
    };
  };
}