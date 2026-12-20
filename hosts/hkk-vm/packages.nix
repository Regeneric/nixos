{ pkgs, ... }:

{
  programs = {
    steam.enable = false;
  };

  home-manager.users.hkk = {
    home.excludePackages = with pkgs; [
      saleae-logic-2
      pulseview
      sigrok-cli
    ];

    programs = {
      vscodium.enable = false;
      vesktop.enable  = false;
    };
  };
}
