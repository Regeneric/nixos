{ config, lib, osConfig, pkgs, ... }:

let
  cfg = config.programs.caelestia;

  names = {
    karakeep        = "Karakeep";
    miniflux        = "Miniflux";
    pihole          = "PiHole";
    rssbridge       = "RSS Bridge";
    searchix        = "Searchix";
    searxng         = "SearXNG";
    beszel          = "Beszel";
    changeio        = "ChangeDetection.io";
    forgejo         = "Forgejo";
    paperless       = "Paperless NGX";
  };

  entries = lib.mapAttrsToList (id: c:
    let
      hosts  = if c.localAddress == null then [] else osConfig.networking.hosts.${c.localAddress} or [];
      host   = lib.findFirst (h: lib.hasSuffix ".itcrowd.net.pl" h) null hosts;
      scheme = if osConfig.networking.${id}.https or false then "https" else "http";
      path   = if id == "pihole" then "/admin/" else "/";
    in
    {
      unit = "container@${id}.service";
      name = names.${id} or id;
      url  = if host == null then "" else "${scheme}://${host}${path}";
    }
  ) osConfig.containers;

  replay = config.hkk.desktop.instantReplay.enable or false;
in
{
  options.programs.caelestia.containers.enable = lib.mkEnableOption "the local containers card in Caelestia";

  config.programs.caelestia = lib.mkIf (cfg.enable && cfg.containers.enable) {
    settings.utilities.cards = {
      keepAwake  = lib.mkDefault false;
      containers = lib.mkDefault true;
    };

    extraPluginPatches = [ ../../../../../patches/caelestia/containers-plugin.patch ];

    extraShellPatches = lib.mkAfter [
      (pkgs.replaceVars ../../../../../patches/caelestia/containers.patch {
        entries  = builtins.toJSON entries;
        recorder = if replay then "InstantReplay" else "Record";
      })
    ];
  };
}