{ config, lib, ... }:

let
  directory = "caelestia/wallpapers";
in
{
  imports = [ ./profiles.nix ];

  options.hkk.caelestia.paths.wallpapersDir = lib.mkOption {
    type     = lib.types.str;
    readOnly = true;
    default  = "${config.xdg.dataHome}/${directory}";
  };

  config = lib.mkIf config.programs.caelestia.enable {
    xdg.dataFile.${directory}.source = ../../../../../../assets/wallpapers;

    # Custom color theme for this specific wallpaper
    hkk.caelestia.wallpapers."akira1.png" = {
      color   = lib.mkDefault "#C7050E";
      flavour = lib.mkDefault "fidelity";
      mode    = lib.mkDefault "dark";

      bar = {
        logo         = lib.mkDefault "onSurfaceVariant";
        activeWindow = lib.mkDefault "onSurfaceVariant";
        clock        = lib.mkDefault "onSurfaceVariant";
        power        = lib.mkDefault "primary";
      };

      overrides = {
        primary  = lib.mkDefault "#FF4545";
        tertiary = lib.mkDefault "#FF4545";
        surface  = lib.mkDefault "#181818";
      };
    };
  };
}