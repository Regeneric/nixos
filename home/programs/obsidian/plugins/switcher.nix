{ lib, ... }:

{
  name   = "switcher";
  enable = lib.mkDefault true;

  settings = {
    showExistingOnly = lib.mkDefault false;
    showAttachments  = lib.mkDefault true;
    showAllFileTypes = lib.mkDefault true;
  };
}
