{ config, lib, options, osConfig, pkgs, caelestiaShell, ... }:

let
  system     = pkgs.stdenv.hostPlatform.system;
  fullCharge = osConfig.systemd.services.hkk-charge-full.enable or false;
  patchesDir = ../../../../../patches/caelestia;

  library = caelestiaShell.inputs.caelestia-lib.packages.${system}.default.overrideAttrs (old: {
    patches = (old.patches or []) ++ [ (patchesDir + "/wallpaper-lib.patch") ];
  });

  cli = (options.programs.caelestia.cli.package.default.override {
    caelestia-lib = library;
  }).overrideAttrs (old: {
    patches = (old.patches or []) ++ [ (patchesDir + "/wallpaper-cli.patch") ];
  });

  shell = options.programs.caelestia.package.default.override (args: {
    caelestia-lib = library;
    caelestia-cli = cli;

    # The shell builds its C++ plugin as a separate derivation.
    stdenv = args.stdenv // {
      mkDerivation = attrs:
        if (attrs.name or "") == "caelestia-qml-plugin" then
          args.stdenv.mkDerivation (attrs // {
            patches = (attrs.patches or []) ++ [ (patchesDir + "/wallpaper-shell.patch") ];
          })
        else args.stdenv.mkDerivation attrs;
    };
  });
in
{
  programs.caelestia = lib.mkIf config.programs.caelestia.enable {
    cli.package = cli;

    package = shell.overrideAttrs (old: {
      patches = (old.patches or []) ++ [
        (patchesDir + "/pam.patch")
        (patchesDir + "/fprint-resume.patch")
        (patchesDir + "/bar-colours.patch")
      ] ++ lib.optional fullCharge (patchesDir + "/charge-full.patch");
    });
  };
}