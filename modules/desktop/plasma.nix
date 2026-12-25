{ config, lib, ... }:

{
  options.hkk.desktop.environment = lib.mkOption {
    type    = lib.types.enum [ "plasma" ];
    default = "plasma";
  };

  config = lib.mkIf (config.hkk.desktop.environment == "plasma") {
    hkk.desktop = {
      terminal    = lib.mkDefault "konsole";
      fileManager = lib.mkDefault "dolphin";
    };

    services.desktopManager.plasma6 = {
      enable               = true;
      enableQt5Integration = lib.mkDefault true;
    };

    services.displayManager.sddm = {
      theme              = lib.mkDefault "breeze";
      wayland.compositor = lib.mkDefault "kwin";
    };
  };
}