{ lib, osConfig, ... }:

{
  imports = [
    ./animations.nix
    ./decorations.nix
    ./layerrules.nix
    ./polkit.nix
    ./windowrules.nix

    ./caelestia
    ./input
    ./power
  ];

  options.hkk.hyprland.workspacePairCount = lib.mkOption {
    type = lib.types.ints.unsigned;
    default = 0;
    description = "Number of paired workspaces per monitor. Zero means no workspace pairs.";
  };

  config.wayland.windowManager.hyprland = {
    enable        = lib.mkDefault osConfig.programs.hyprland.enable;
    package       = null;
    portalPackage = null;
  };
}