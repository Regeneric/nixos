{ config, lib, options, ... }:

let
  hypr = config.wayland.windowManager.hyprland;

  settings = {
    Wallet = {
      "Enabled"              = true;
      "Default Wallet"       = "kdewallet";
      "Use One Wallet"       = true;
      "Close When Idle"      = false;
      "Close on Screensaver" = false;
      "Leave Open"           = true;
      "Launch Manager"       = false;
    };

    KSecretD.Enabled = true;
    "org.freedesktop.secrets".apiEnabled = true;
  };
in
{
  programs.plasma.resetFilesExclude = [ "kwalletrc" ];

  xdg.configFile."kwalletrc" = {
    force = true;
    text  = lib.generators.toINI {} settings;
  };

  wayland.windowManager.hyprland.systemd.variables = lib.mkIf hypr.enable (
    options.wayland.windowManager.hyprland.systemd.variables.default
    ++ [ "PAM_KWALLET5_LOGIN" ]
  );

  systemd.user.targets = lib.mkIf (hypr.enable && hypr.systemd.enable) {
    hyprland-session.Unit.Wants = [ "plasma-kwallet-pam.service" ];
  };
}