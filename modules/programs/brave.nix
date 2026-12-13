{ lib, ... }:

{
  programs.chromium = {
    enable = lib.mkDefault true;

    # brave://policy
    extraOpts = {
      BraveRewardsDisabled     = lib.mkDefault true;
      BraveWalletDisabled      = lib.mkDefault true;
      BraveVPNDisabled         = lib.mkDefault true;
      BraveAIChatEnabled       = lib.mkDefault false;
      BraveNewsDisabled        = lib.mkDefault true;
      BraveP3AEnabled          = lib.mkDefault false;
      BraveStatsPingEnabled    = lib.mkDefault false;
      BraveWebDiscoveryEnabled = lib.mkDefault false;
      SystemTitleBarEnabled    = lib.mkDefault true;
    };

    extraOptsRecommended = {
      BookmarkBarEnabled              = lib.mkDefault true;
      BackgroundModeEnabled           = lib.mkDefault false;
      HardwareAccelerationModeEnabled = lib.mkDefault true;
      SpellcheckEnabled               = lib.mkDefault true;
      SpellcheckLanguage              = lib.mkDefault [ "pl" "en-US" ];
    };
  };
}
