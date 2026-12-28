{ config, lib }:

let
  names = [
    "searxng"
    "searchix"
  ];

  enabled = name: config.networking.${name}.enable or false;
in
lib.genAttrs (lib.filter enabled names) (name: config.containers.${name})