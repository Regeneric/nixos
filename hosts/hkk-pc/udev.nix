{ pkgs, ... }:

{
  imports = [
    ../../modules/udev/aula-f87.nix
    ../../modules/udev/hyperx-cloud-alpha-wireless.nix
    ../../modules/udev/rpi-pico.nix
    ../../modules/udev/saleae-logic-2.nix
  ];

  users.groups.hid = {};

  # I2C for screen brightness control
  boot.kernelModules         = [ "i2c-dev" ];
  services.udev.packages     = [ pkgs.ddcutil ];
  environment.systemPackages = [ pkgs.ddcutil ];
}