{ lib, pkgs, ... }:

{
  programs.vscodium = {
    mutableExtensionsDir = lib.mkDefault true;

    profiles.default = {
      mutableUserSettings = lib.mkDefault true;

      userSettings = {
        "window.titleBarStyle"            = lib.mkDefault "native";
        "window.customTitleBarVisibility" = lib.mkDefault "never";
      };

      extensions = import ./common.nix { inherit pkgs; };
    };
  };
}
