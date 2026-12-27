{ lib, osConfig, ... }:

{
  config = lib.mkIf (osConfig.hkk.desktop.fileManager == "thunar") {
    xfconf.settings.thunar.last-menubar-visible = false;
  };
}