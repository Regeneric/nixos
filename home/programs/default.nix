{ lib, pkgs, ... }:

{
  # Home Manager
  home-manager.users.hkk = { config, ... }: {
    imports = [
      ./brave.nix
      ./discord.nix
      ./fastfetch.nix

      ./obsidian
      ./vscodium
    ];

    options.home = {
      excludePackages = lib.mkOption {
        type    = lib.types.listOf lib.types.package;
        default = [ ];
      };

      packageTransforms = lib.mkOption {
        type    = lib.types.listOf (lib.types.functionTo lib.types.package);
        default = [];
      };

      packages = lib.mkOption {
        apply = packages:
          let
            included = lib.subtractLists config.home.excludePackages packages;
          in
          map (package: lib.pipe package config.home.packageTransforms) included;
      };
    };

    config.home.packages = with pkgs; lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) [
      kdePackages.filelight
      saleae-logic-2
      pulseview
      sigrok-cli
      spotify
      pciutils
      usbutils
    ];

    config.programs = {
      brave.enable     = lib.mkDefault true;    # brave.nix
      btop.enable      = lib.mkDefault true;
      fastfetch.enable = lib.mkDefault true;    # fastfetch.nix
      git.enable       = lib.mkDefault true;
      htop.enable      = lib.mkDefault true;
      jq.enable        = lib.mkDefault true;
      mangohud.enable  = lib.mkDefault true;
      mpv.enable       = lib.mkDefault true;    # mpv.nix
      obsidian.enable  = lib.mkDefault true;    # obsidian/default.nix
      vesktop.enable   = lib.mkDefault true;    # discord.nix
      vim.enable       = lib.mkDefault true;
      vscodium.enable  = lib.mkDefault true;
    };
  };

  # NixOS
  programs = {
    steam.enable         = lib.mkDefault true;
    coolercontrol.enable = lib.mkDefault true;
  };
}