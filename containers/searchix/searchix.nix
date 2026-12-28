web:
{ pkgs, ... }:

let
  settings = (pkgs.formats.toml { }).generate "searchix.toml" {
    DataPath = "/var/lib/searchix";

    Web = {
      ListenAddress = web.address;
      Port          = web.port;
      BaseURL       = web.baseURL;
      Environment   = "production";
      LogRequests   = false;
    };

    Importer.Sources = {
      nixos = {
        Enable  = true;
        Fetcher = "channel-nixpkgs";
        Channel = "nixos-unstable";
      };

      nixpkgs = {
        Enable  = true;
        Channel = "nixos-unstable";
      };

      home-manager.Enable = true;
    };
  };

  searchix = "${pkgs.searchix}/bin/searchix-web --config ${settings}";
in
{
  systemd.services.searchix = {
    description = "Searchix";
    wantedBy    = [ "multi-user.target" ];
    wants       = [ "network-online.target" ];
    after       = [ "network-online.target" ];
    path        = [ pkgs.nix ];

    environment = {
      HOME       = "/var/lib/searchix";
      NIX_PATH   = "nixpkgs=channel:nixos-unstable";
      NIX_REMOTE = "daemon";
    };

    serviceConfig = {
      Type             = "notify";
      NotifyAccess     = "main";
      DynamicUser      = true;
      StateDirectory   = "searchix";
      WorkingDirectory = "/var/lib/searchix";
      ExecStartPre     = "${searchix} check-config";
      ExecStart        = "${searchix} serve";
      Restart          = "on-failure";
      RestartSec       = "10s";
    };
  };
}