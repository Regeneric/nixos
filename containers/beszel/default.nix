{ config, lib, ... }:

let
  cfg = config.networking.beszel;
  web = import ./web.nix cfg;
in
{
  imports = [
    (import ../runtime.nix "beszel")
    (import ../networking.nix "beszel")
    (import ../firewall.nix "beszel")

    ./agent.nix
    ./firewall.nix
    (import ./https.nix web)
    (import ./nginx.nix web)
    ./secrets.nix
  ];

  options.networking.beszel = {
    enable = lib.mkEnableOption "Local Beszel monitoring";
    admin.email = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Email for the initial Beszel administrator.";
    };
  };

  config = lib.mkIf cfg.enable {
    containers.beszel = {
      hostAddress  = lib.mkDefault "172.20.59.1";
      localAddress = lib.mkDefault "172.20.59.2";

      config.imports = [
        ../logs.nix
        ./logs.nix
        (import ./hub.nix {
          inherit web;
          inherit (config.networking) hostName;
          inherit (cfg.admin) email;
        })
      ];
    };
  };
}