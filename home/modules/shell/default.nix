{ lib, pkgs, ... }:

let
  rgi = pkgs.writeShellApplication {
    name = "rgi";

    runtimeInputs = with pkgs; [
      ripgrep
      fzf
      bat
    ];

    text = ''
      exec fzf --ansi --disabled --query "$*" \
        --with-shell '${pkgs.bash}/bin/bash -c' \
        --prompt 'Search> ' \
        --bind 'start,change:reload:if test -n {q}; then rg --column --line-number --no-heading --color=always --smart-case -- {q} . || true; fi' \
        --delimiter ':' \
        --preview 'bat --color=always --style=numbers --highlight-line {2} -- {1}' \
        --preview-window 'right,60%,+{2}/2' \
        </dev/null
    '';
  };
in
{
  imports = [
    ./aliases.nix
    ./atuin.nix
    ./eza.nix
    ./fzf.nix
    ./starship.nix
    ./zoxide.nix

    ./direnv
  ];

  home.packages = with pkgs; [
    fd
    bat
    ripgrep
    rgi
  ];

  programs = {
    bash.enable = lib.mkDefault true;
    nushell.enable = lib.mkDefault true;

    zsh = {
      enable                    = lib.mkDefault true;
      enableCompletion          = lib.mkDefault true;
      autosuggestion.enable     = lib.mkDefault true;
      syntaxHighlighting.enable = lib.mkDefault true;

      initContent = ''
        bindkey '^[[1;5D' backward-word
        bindkey '^[[1;5C' forward-word
      '';
    };

    # https://starship.rs/
    starship = {
      enable                   = lib.mkDefault true;
      enableZshIntegration     = lib.mkDefault true;
      enableBashIntegration    = lib.mkDefault true;
      enableNushellIntegration = lib.mkDefault true;
    };

    # https://atuin.sh/
    atuin = {
      enable                   = lib.mkDefault true;
      enableZshIntegration     = lib.mkDefault true;
      enableBashIntegration    = lib.mkDefault true;
      enableNushellIntegration = lib.mkDefault true;
    };

    # https://zoxide.org/
    zoxide = {
      enable                   = lib.mkDefault true;
      enableZshIntegration     = lib.mkDefault true;
      enableBashIntegration    = lib.mkDefault true;
      enableNushellIntegration = lib.mkDefault true;
    };

    # https://github.com/junegunn/fzf
    fzf = {
      enable                   = lib.mkDefault true;
      enableZshIntegration     = lib.mkDefault true;
      enableBashIntegration    = lib.mkDefault true;
      enableNushellIntegration = lib.mkDefault true;
    };

    # https://eza.rocks/
    eza = {
      enable                   = lib.mkDefault true;
      enableZshIntegration     = lib.mkDefault true;
      enableBashIntegration    = lib.mkDefault true;
      enableNushellIntegration = lib.mkDefault false;
    };

    # https://direnv.net/
    direnv = {
      enable               = lib.mkDefault true;
      enableZshIntegration = lib.mkDefault true;
      enableGitIntegration = lib.mkDefault true;
      nix-direnv.enable    = lib.mkDefault true;
    };
  };
}
