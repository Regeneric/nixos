{ config, lib, pkgs, ... }:

let
  konsole = pkgs.kdePackages.konsole;
  konsoleWrap = pkgs.symlinkJoin {
    name  = "konsole-wrap";
    paths = [ konsole ];
    nativeBuildInputs = [ pkgs.makeWrapper ];

    postBuild = ''
      rm "$out/bin/konsole"
      makeWrapper ${konsole}/bin/konsole "$out/bin/konsole" --add-flags "--hide-toolbars"
    '';

    inherit (konsole) meta;
  };
in
{
  options.hkk.desktop.terminal = lib.mkOption {
    type = lib.types.enum [ "konsole" ];
  };

  config = {
    environment.plasma6.excludePackages = lib.mkIf config.services.desktopManager.plasma6.enable [ konsole ];
    environment.systemPackages = lib.mkIf (config.hkk.desktop.terminal == "konsole") [ konsoleWrap ];
  };
}