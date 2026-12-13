{ lib, ... }:

{
  name   = "daily-notes";
  enable = lib.mkDefault true;

  settings = {
    format   = lib.mkDefault "YYYY/MM/YYYY-MM-DD";
    folder   = lib.mkDefault "Daily";
    template = lib.mkDefault "Templates/Daily";
    autorun  = lib.mkDefault false;
  };
}
