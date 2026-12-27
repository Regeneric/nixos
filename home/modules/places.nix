{ config, lib, osConfig, ... }:

let
  dirs = config.xdg.userDirs;
  home = config.home.homeDirectory;

  local = path:
    if path == null then "" else
    "file://" + lib.concatMapStringsSep "/" lib.strings.escapeURL (lib.splitString "/" path);

  urls = {
    home      = local home;
    desktop   = local dirs.desktop;
    documents = local dirs.documents;
    projects  = local dirs.projects;
    downloads = local dirs.download;
    music     = local dirs.music;
    pictures  = local dirs.pictures;
    videos    = local dirs.videos;
    trash     = "trash:/";
  };

  ramdisks = lib.filterAttrs (_: disk: disk.enable) osConfig.hkk.storage.ramdisks;
  shared   = { inherit local urls ramdisks; };
in
{
  imports = [
    (import ./dolphin/places.nix shared)
    (import ./thunar/places.nix shared)
  ];

  options.hkk.places = lib.mapAttrs (name: _: {
    enable = lib.mkEnableOption "Show ${name} in Places";
  }) urls;

  config.hkk.places = {
    home.enable      = lib.mkDefault true;
    desktop.enable   = lib.mkDefault false;
    documents.enable = lib.mkDefault true;
    projects.enable  = lib.mkDefault true;
    downloads.enable = lib.mkDefault true;
    music.enable     = lib.mkDefault false;
    pictures.enable  = lib.mkDefault true;
    videos.enable    = lib.mkDefault false;
    trash.enable     = lib.mkDefault true;
  };
}