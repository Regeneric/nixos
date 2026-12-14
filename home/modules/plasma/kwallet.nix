{ lib, ... }:

{ 
  programs.plasma.configFile."kwalletrc" = {
    Wallet = {
      "Enabled"              = lib.mkDefault true;
      "Default Wallet"       = lib.mkDefault "kdewallet";
      "Use One Wallet"       = lib.mkDefault true;
      "Close When Idle"      = lib.mkDefault false;
      "Close on Screensaver" = lib.mkDefault false;
      "Leave Open"           = lib.mkDefault true;
      "Launch Manager"       = lib.mkDefault false;
    };

    KSecretD.Enabled = lib.mkDefault true;
    "org.freedesktop.secrets".apiEnabled = lib.mkDefault true;
  };
}
