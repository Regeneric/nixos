{ pkgs, ... }:

{
  programs = {
    steam.enable         = false;
    coolercontrol.enable = false;
  };

  home-manager.users.hkk = {
    home.packages = with pkgs; [
      spotify-player

      (callPackage ../../packages/saleae-logic-2 {})
    ];

    home.excludePackages = with pkgs; [];

    programs = {
      mangohud.enable = false;
      mpv.enable      = false;
    };
  };
}
