{ lib, ... }:

{
  imports = [
    ./tests.nix
  ];

  services.smartd = {
    enable     = lib.mkDefault true;
    autodetect = lib.mkDefault true;

    notifications = {
      wall.enable             = lib.mkDefault true;
      systembus-notify.enable = lib.mkDefault true;
      mail.enable             = lib.mkDefault false;
    };
  };
}
