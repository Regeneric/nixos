{ lib, ... }:

{
  name   = "file-recovery";
  enable = lib.mkDefault true;

  settings = {
    intervalMinutes = lib.mkDefault 5;
    keepDays        = lib.mkDefault 30;
  };
}
