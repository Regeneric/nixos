{ config, lib, ... }:

let
  cfg = config.networking.paperless;
  net = config.containers.paperless;
  web = import ./web.nix cfg;
in
{
  imports = [
    (import ../runtime.nix "paperless")
    (import ../networking.nix "paperless")
    (import ../firewall.nix "paperless")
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

    office.enable = lib.mkEnableOption "Office and EML support via Tika and Gotenberg";
  };

  config = lib.mkIf cfg.enable {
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