{ lib, ... }:

{ 
  hardware = {
    enableRedistributableFirmware = lib.mkDefault true;
    enableAllFirmware             = lib.mkDefault true;
    wirelessRegulatoryDatabase    = lib.mkDefault true;
  };

  services.fwupd.enable = lib.mkDefault true;
}
