{ config, lib }:

let
  names = [
    "searxng"
    "searchix"
    "miniflux"
    "rssbridge"
    "karakeep"
  ];

  enabled = name: config.networking.${name}.enable or false;
in
lib.genAttrs (lib.filter enabled names) (name: config.containers.${name})