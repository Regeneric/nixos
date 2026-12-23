{ config, lib, ... }:

{
  options.hkk.desktop.environment = lib.mkOption {
    type = lib.types.enum [ "hyprland" ];
  };

  config = lib.mkIf (config.hkk.desktop.environment == "hyprland") {
    programs.hyprland.enable = true;
  };
}