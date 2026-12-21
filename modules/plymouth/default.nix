{ lib, pkgs, ... }:

{
  boot = {
    plymouth = {
      enable = lib.mkDefault true;
      theme  = lib.mkDefault "colorful_sliced";

      themePackages = [
        (pkgs.adi1090x-plymouth-themes.override {
          selected_themes = [ "colorful_sliced" ];
        })
      ];
    };
  };
}
