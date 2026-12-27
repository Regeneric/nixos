{ config, lib, ... }:

let
  directory = "caelestia/wallpapers";
in
{
  options.hkk.caelestia.paths.wallpapersDir = lib.mkOption {
    type     = lib.types.str;
    readOnly = true;
    default  = "${config.xdg.dataHome}/${directory}";
  };

  config = lib.mkIf config.programs.caelestia.enable {
    xdg.dataFile.${directory}.source = ../../../../../../assets/wallpapers;
  };
}