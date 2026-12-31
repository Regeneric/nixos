{ lib, osConfig, ... }:

{
  imports = [ ./actions.nix ];

  config = lib.mkIf (osConfig.hkk.desktop.fileManager == "thunar") {
    xfconf.settings.thunar.last-menubar-visible = false;

    # I want to use whatever terminal is configured for user
    xdg.configFile."xfce4/helpers.rc".text = lib.generators.toKeyValue {} {
      TerminalEmulator = osConfig.hkk.desktop.terminal;
    };
  };
}