{ pkgs, ... }:

let
  codium = import ../../../home/programs/vscodium/launcher.nix {
    inherit pkgs;
    profile = ../../../home/programs/vscodium/profiles/rpi/go;
  };
in
{
  rpi-go = pkgs.mkShell {
    packages = with pkgs; [
      codium
      go
      gopls
      delve
      gotools
      go-tools

      pkg-config
      libgpiod
      i2c-tools
      spi-tools

      pulseview
      sigrok-cli
      sigrok-firmware-fx2lafw
    ];

    GOTOOLCHAIN = "local";
  };
}