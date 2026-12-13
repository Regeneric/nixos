{ lib, ...}:

{
  name   = "backlink";
  enable = lib.mkDefault true;

  settings = {
    backlinkInDocument = lib.mkDefault true;
  };
}
