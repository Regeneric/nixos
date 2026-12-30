{ config, lib, ... }:

let
  cfg         = config.networking.karakeep;
  hostAddress = config.containers.karakeep.hostAddress;
  web         = import ./web.nix cfg;
in
{
  imports = [
    (import ../runtime.nix "karakeep")
    (import ../networking.nix "karakeep")
    (import ../firewall.nix "karakeep")

    (import ./firewall.nix web)
    (import ./https.nix web)
    (import ./nginx.nix web)
    ./github.nix
    ./secrets.nix
    ./users.nix
  ];

  options.networking.karakeep.enable = lib.mkEnableOption "Local Karakeep container";

  config = lib.mkIf cfg.enable {
    containers.karakeep = {
      hostAddress  = lib.mkDefault "172.20.58.1";
      localAddress = lib.mkDefault "172.20.58.2";

      config = {
        imports = [
          ../logs.nix
          ./logs.nix
          (import ./karakeep.nix web)
        ];

        networking.nameservers = [ hostAddress ];
        systemd.services.nscd.environment.NSNCD_IGNORE_HOSTS = "true";
      };
    };
  };
}