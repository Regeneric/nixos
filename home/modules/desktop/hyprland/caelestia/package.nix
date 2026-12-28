{ config, lib, options, pkgs, caelestiaShell, ... }:

let
  system     = pkgs.stdenv.hostPlatform.system;
  cfg        = config.programs.caelestia;
  patchesDir = ../../../../../patches/caelestia;

  library = caelestiaShell.inputs.caelestia-lib.packages.${system}.default.overrideAttrs (old: {
    patches = (old.patches or []) ++ [
      (patchesDir + "/wallpaper-lib.patch")
      (patchesDir + "/terminal-selection.patch")
    ];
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
            patches = (attrs.patches or []) ++ [
              (patchesDir + "/wallpaper-shell.patch")
            ] ++ cfg.extraPluginPatches;
          })
        else args.stdenv.mkDerivation attrs;
    };
  });
in
{
  options.programs.caelestia = {
    extraPluginPatches = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [];
      description = "Additional patches for the Caelestia QML plugin.";
    };

    extraShellPatches = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [];
      description = "Additional patches for the Caelestia shell.";
    };
  };

  config.programs.caelestia = lib.mkIf cfg.enable {
    cli.package = cli;

    package = shell.overrideAttrs (old: {
      patches = (old.patches or []) ++ [
        (patchesDir + "/pam.patch")
        (patchesDir + "/bar-colours.patch")
      ] ++ cfg.extraShellPatches;
    });
  };
}