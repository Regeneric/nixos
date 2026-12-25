{ lib, osConfig, ... }:

let
  portalEnabled = osConfig.systemd.user.services ? hkk-portal-notify;
in
{
  programs.plasma.configFile = {
    "plasmanotifyrc" = {
      "Applications/org.kde.spectacle" = {
        ShowPopups          = lib.mkDefault false;
        ShowInHistory       = lib.mkDefault false;
        ShowBadges          = lib.mkDefault false;
        ShowPopupsInDndMode = lib.mkDefault false;
      };

      "Applications/vesktop" = {
        ShowPopups          = lib.mkDefault false;
        ShowInHistory       = lib.mkDefault false;
        ShowBadges          = lib.mkDefault false;
        ShowPopupsInDndMode = lib.mkDefault false;
      };
    };

    "networkmanagement.notifyrc" = lib.mkIf portalEnabled {
      "Event\\/CaptivePortal".Action       = lib.mkDefault "None";
      "Event\\/LimitedConnectivity".Action = lib.mkDefault "None";
    };
  };
}
