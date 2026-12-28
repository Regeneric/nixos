{ pkgs, ... }:

{
  name = "nixos";

  # Custom settings for `nixos` profile
  userSettings = { };

  extensions = with pkgs.nix-vscode-extensions.vscode-marketplace-release; [
    jnoortheen.nix-ide
    ombratteng.nftables
  ];
}