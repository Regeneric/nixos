{ lib, ... }:

{
  imports = [
    ./plasma.nix
    ./hyprland.nix
    ./sddm.nix
  ];

  options.hkk.desktop.environment = lib.mkOption {
    type        = lib.types.enum [];
    description = "Desktop environment selected for this host.";
  };

  config = {
    hardware.graphics.enable = lib.mkDefault true;
    services.xserver.enable  = lib.mkDefault false;
  };
}