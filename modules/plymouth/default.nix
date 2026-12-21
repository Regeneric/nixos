{ config, lib, ... }:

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

    kernelParams = lib.mkIf config.boot.plymouth.enable [
      "quiet"
    ];
  };
}
