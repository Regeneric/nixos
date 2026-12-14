{ lib, ... }:

{
  programs.plasma.configFile."plasmanotifyrc" = {
    "Applications/org.kde.spectacle" = {
      ShowPopups          = lib.mkDefault false;
      ShowInHistory       = lib.mkDefault false;
      ShowBadges          = lib.mkDefault false;
      ShowPopupsInDndMode = lib.mkDefault false;
    };
  };
}
