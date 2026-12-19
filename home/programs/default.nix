{ lib, pkgs, ... }:

{
  imports = [
    ./brave.nix
    ./discord.nix
    ./fastfetch.nix

    ./obsidian
  ];

  home.packages = with pkgs; [
    kdePackages.filelight
  ];

  programs = {
    git.enable       = lib.mkDefault true;
    vim.enable       = lib.mkDefault true;
    btop.enable      = lib.mkDefault true;
    fastfetch.enable = lib.mkDefault true;    # fastfetch.nix
    vesktop.enable   = lib.mkDefault true;    # discord.nix
    brave.enable     = lib.mkDefault true;    # brave.nix
    obsidian.enable  = lib.mkDefault true;    # obsidian/default.nix
  };
}
