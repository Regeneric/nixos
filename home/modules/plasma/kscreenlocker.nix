{ lib, ... }:

{
  programs.plasma = {
    kscreenlocker = {
      autoLock         = lib.mkDefault false;
      lockOnResume     = lib.mkDefault true;
      passwordRequired = lib.mkDefault true; 
    };
  };
}
