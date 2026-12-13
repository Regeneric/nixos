{ lib, ... }:

{
  name   = "note-composer";
  enable = lib.mkDefault true;

  settings = {
    extractBehavior  = lib.mkDefault "link";
    askBeforeMerging = lib.mkDefault true;
  };
}
