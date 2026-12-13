{ lib, ... }:

{
  name   = "page-preview";
  enable = lib.mkDefault true;

  settings = {
    editor    = lib.mkDefault true;
    preview   = lib.mkDefault false;
    bookmarks = lib.mkDefault true;
    bases     = lib.mkDefault true;  
  };
}
