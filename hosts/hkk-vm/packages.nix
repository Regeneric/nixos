{ pkgs, ... }:

{
  programs = {
    steam.enable         = false;
    coolercontrol.enable = false;
  };

  home-manager.users.hkk = {
    home.packages = with pkgs; [];

    home.excludePackages = with pkgs; [
      saleae-logic-2
      pulseview
      sigrok-cli
      spotify
    ];

    programs = {
      vscodium.enable = false;
      vesktop.enable  = false;
      mangohud.enable = false;
    };
  };
}
