{ lib, ... }:

{
  programs.plasma = {
    kscreenlocker = {
      autoLock         = lib.mkDefault false;
      lockOnResume     = lib.mkDefault true;
      passwordRequired = lib.mkDefault true;

      appearance = {
        wallpaper = lib.mkDefault "${../../../../assets/wallpapers/akira1.png}";
      };
    };
  };
}
