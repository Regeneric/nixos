{ lib, ... }:

{
  programs.foot = {
    package = null;

    settings = {
      main = {
        font = lib.mkDefault "JetBrainsMono Nerd Font Mono:size=11";
      };

      colors-dark.alpha  = lib.mkDefault "0.93";
      colors-light.alpha = lib.mkDefault "0.93";

      cursor = {
        style = lib.mkDefault "underline";
        blink = lib.mkDefault true;
      };

      scrollback = {
        lines = lib.mkDefault 10000;
      };
    };
  };
}