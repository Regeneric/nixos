{ lib, ... }:

{
  hardware.bluetooth = {
    enable      = lib.mkDefault true;
    powerOnBoot = lib.mkDefault true;

    settings = {
      General = {
        ControllerMode = lib.mkDefault "dual";
      };
    };
  };
}
