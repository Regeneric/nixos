{ config, lib, osConfig, pkgs, ... }:

let
  desktop = osConfig.hkk.desktop;
  hypr    = config.wayland.windowManager.hyprland;
in
{
  imports = [
    ./audio-mixer.nix
    ./caps-lock-dot.nix
    ./clipboard.nix
    ./containers.nix
    ./devshell.nix
    ./help.nix
    ./instant-replay.nix
    ./keybinds.nix
    ./lock.nix
    ./network.nix
    ./night-light.nix
    ./notifications.nix
    ./package.nix
    ./paired-workspaces.nix
    ./peripherals.nix
    ./presentation.nix
    ./privacy.nix
    ./projects.nix
    ./scan.nix
    ./system.nix
    ./usb.nix

    ./game-mode
    ./theme
  ];

  xdg.configFile."mpv/scripts/caelestia.lua" =
    lib.mkIf (config.programs.mpv.enable && config.programs.caelestia.enable) {
      source = ./theme/mpv.lua;
    };

  programs.caelestia = lib.mkIf hypr.enable {
    enable     = lib.mkDefault true;
    cli.enable = lib.mkDefault true;

    extraShellPatches = lib.mkAfter [
      ../../../../../patches/caelestia/notifications.patch
    ];

    systemd = {
      enable = lib.mkDefault true;
      target = lib.mkDefault "hyprland-session.target";
    };

    settings.bar.tray.hiddenIcons    = [ "blueman" ];
    settings.session.commands.logout = lib.mkDefault [
      (lib.getExe' pkgs.systemd "systemd-run")
      "--user"
      "--scope"
      "--collect"
      "--quiet"
      "--"
      (lib.getExe pkgs.hyprshutdown)
    ];

    settings.general = {
      apps = {
        terminal = lib.mkDefault [ desktop.terminal ];
        explorer = lib.mkDefault [ desktop.fileManager ];
        playback = lib.mkDefault [ (if config.programs.mpv.enable then "mpv" else "xdg-open") ];
      };

      idle = {
        lockBeforeSleep = lib.mkDefault true;
        timeouts        = lib.mkDefault [];
      };
    };
  };
}