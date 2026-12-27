{ config, lib, osConfig, ... }:

let
  desktop = osConfig.hkk.desktop;
  hypr    = config.wayland.windowManager.hyprland;
in
{
  imports = [
    ./keybinds.nix
    ./lock.nix
    ./package.nix

    ./theme
  ];

  programs.caelestia = lib.mkIf hypr.enable {
    enable     = lib.mkDefault true;
    cli.enable = lib.mkDefault true;

    systemd = {
      enable = lib.mkDefault true;
      target = lib.mkDefault "hyprland-session.target";
    };

    settings.general = {
      apps = {
        terminal = lib.mkDefault [ desktop.terminal ];
        explorer = lib.mkDefault [ desktop.fileManager ];
      };

      idle = {
        lockBeforeSleep = lib.mkDefault true;
        timeouts        = lib.mkDefault [];
      };
    };
  };
}