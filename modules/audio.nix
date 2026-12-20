{ config, lib, ... }:

{
  security.rtkit.enable      = lib.mkDefault config.services.pipewire.enable;
  services.pulseaudio.enable = lib.mkDefault false;

  services.pipewire = {
    enable = lib.mkDefault true;

    alsa = {
      enable       = lib.mkDefault true;
      support32Bit = lib.mkDefault true;
    };

    pulse.enable       = lib.mkDefault true;
    wireplumber.enable = lib.mkDefault config.services.pipewire.enable;
  };
}
