{ config, lib, ... }:

let
  cfg = config.hkk.caelestia;

  enabled = cfg.theme.targets.terminal
    && cfg.templates.starship
    && config.programs.starship.enable;

  segment = color: modules:
    "([](fg:color_fg0 bg:${color})${modules}[](fg:${color} bg:color_fg0))";
in
{
  options.hkk.caelestia.templates.starship =
    lib.mkEnableOption "Caelestia colours for Starship";

  config = lib.mkIf config.programs.caelestia.enable {
    hkk.caelestia.templates.starship = lib.mkDefault true;

    programs.starship.settings = lib.mkIf enabled {
      palette = lib.mkDefault "caelestia";

      palettes.caelestia = lib.mapAttrs (_: lib.mkDefault) {
        color_fg0    = "0";   # Text and separators
        color_orange = "13";  # OS and username
        color_yellow = "3";   # Directory
        color_aqua   = "4";   # Git
        color_blue   = "9";   # Languages
        color_bg3    = "6";   # Environments
        color_bg1    = "7";   # Clock
        color_green  = "10";
        color_red    = "9";
        color_purple = "13";
      };

      format = lib.mkDefault (lib.concatStrings [
        "[](fg:color_orange)$os$username[](fg:color_orange bg:color_fg0)"
        (segment "color_yellow" "$directory")
        (segment "color_aqua" "$git_branch$git_status")
        (segment "color_blue" "$c$cpp$rust$golang$nodejs$bun$php$java$kotlin$haskell$python")
        (segment "color_bg3" "$docker_context$conda$pixi")
        "[](fg:color_fg0 bg:color_bg1)$time[ ](fg:color_bg1)"
        "$line_break$character"
      ]);

      docker_context.format = lib.mkDefault "[[ $symbol( $context) ](fg:color_fg0 bg:color_bg3)]($style)";
      conda.format          = lib.mkDefault "[[ $symbol( $environment) ](fg:color_fg0 bg:color_bg3)]($style)";
    };
  };
}