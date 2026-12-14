{ lib, ... }:

{
  imports = [
    ./places.nix
    ./trash.nix
  ];

  hkk.dolphin.places = {
    home.enable      = lib.mkDefault true;
    desktop.enable   = lib.mkDefault false;
    documents.enable = lib.mkDefault true;
    projects.enable  = lib.mkDefault true;
    downloads.enable = lib.mkDefault true;
    music.enable     = lib.mkDefault false;
    pictures.enable  = lib.mkDefault true;
    videos.enable    = lib.mkDefault false;
    trash.enable     = lib.mkDefault true;
  };
}
