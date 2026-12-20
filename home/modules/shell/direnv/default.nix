{ lib, ... }:

{
  programs.direnv = {
    config.global = {
      hide_env_diff = lib.mkDefault true;
      log_filter    = lib.mkDefault "^(loading |using flake |cache )";
    };

    stdlib = builtins.readFile ./stdlib.sh;
  };
}