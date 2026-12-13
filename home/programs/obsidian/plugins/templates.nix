{ lib, ... }:

{
  name   = "templates";
  enable = lib.mkDefault true;

  settings = {
    folder     = lib.mkDefault "Templates";
    dateFormat = lib.mkDefault "YYYY-MM-DD";
    timeFormat = lib.mkDefault "HH:mm:ss";
  };
}
