{ lib, ... }:

{
  programs.foot = {
    package = null;

    settings = {
      main = {
        font = lib.mkDefault "JetBrainsMono Nerd Font Mono:size=11";
      };

      scrollback = {
        lines = lib.mkDefault 10000;
      };
    };
  };
}