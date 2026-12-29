{ lib, ... }:

{
  programs.foot = {
    package = null;

    settings = {
      main = {
        font = lib.mkDefault "JetBrainsMono Nerd Font Mono:size=11";
        pad  = lib.mkDefault "16x12";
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

      mouse-bindings = {
        select-extend  = lib.mkDefault "none";
        clipboard-copy = lib.mkDefault "BTN_RIGHT";
      };
    };
  };
}