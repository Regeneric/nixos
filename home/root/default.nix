{ lib, ... }:

{
  imports = [
    ../programs/fastfetch.nix
    ../modules/git.nix

    ../modules/shell
  ];

  programs = {
    vim.enable       = lib.mkDefault true;
    htop.enable      = lib.mkDefault true;
    fastfetch.enable = lib.mkDefault true;
  };

  home.stateVersion = "26.11";
}
