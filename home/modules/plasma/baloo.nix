{ lib, ... }:

{
  programs.plasma.configFile."baloofilerc" = {
    "Basic Settings" = {
      "Indexing-Enabled" = lib.mkDefault true;
    };

    General = {
      "only basic indexing"  = lib.mkDefault true;
      "index hidden folders" = lib.mkDefault false;

      "db version" = {
        persistent = lib.mkDefault true;
        # immutable  = lib.mkDefault false;
      };
    };
  };
}
