{ config, lib, osConfig, ... }:

let
  terminal = osConfig.hkk.desktop.terminal;
  konsole  = terminal == "konsole";
in
{
  imports = [
    ./konsole.nix
  ];

  programs.konsole.enable = konsole;

  programs.foot = {
    enable  = terminal == "foot";
    package = null;
  };

  # Plasma Manager only writes konsolerc when Plasma is enabled.
  xdg.configFile."konsolerc" = lib.mkIf (konsole && !config.programs.plasma.enable) {
    force = true;
    text = lib.generators.toINI {} (
      lib.mapAttrs (_: lib.mapAttrs (_: entry: entry.value))
        config.programs.plasma.configFile.konsolerc
    );
  };
}