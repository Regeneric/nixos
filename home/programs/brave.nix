{ osConfig, lib, pkgs, ... }:

let
  plasma = osConfig.services.desktopManager.plasma6.enable;
in
{
  programs.brave = {
    package = lib.mkDefault pkgs.brave-origin;

    extensions = lib.mkDefault ([
      { id = "nngceckbapebfimnlniiiahkandclblb"; }  # Bitwarden
      { id = "djflhoibgkdhkhhcedjiklpkjnoahfmg"; }  # User-Agent Switcher
      { id = "jocbgkoackihphodedlefohapackjmna"; }  # Measure It
      { id = "ndpmhjnlfkgfalaieeneneenijondgag"; }  # YouTube Anti Translate
      { id = "mnjggcdmjocbbbhaepdhchncahnbgone"; }  # SponsorBlock
      { id = "eimadpbcbfnmbkopoojfekhnkhdbieeh"; }  # Dark Reader
      { id = "bfbameneiokkgbdmiekhjnmfkcnldhhm"; }  # Web Developer
      { id = "gebbhagfogifgggkldgodflihgfeippi"; }  # Return YouTube Dislikes
      { id = "igdgdlihohidgldoodpoljhbhgmdpbol"; }  # History Blocklist
      { id = "lpcaedmchfhocbbapmcbpinfpgnhiddi"; }  # Google Keep
    ] ++ lib.optionals plasma [
      { id = "cimiefiiaegbelhefglklhhakcgmhkai"; }  # Plasma Shell Integration
    ]);

    commandLineArgs = lib.mkDefault [
      "--ozone-platform=wayland"
      "--password-store=kwallet6"
      "--force-dark-mode"
    ];

    dictionaries = lib.mkDefault (with pkgs.hunspellDictsChromium; [
      en_US
      (mkDictFromChromium {
        shortName        = "pl-pl";
        dictFileName     = "pl-PL-3-0.bdic";
        shortDescription = "Polish (Poland)";
      })
    ]);

    nativeMessagingHosts = lib.mkDefault (lib.optional plasma pkgs.kdePackages.plasma-browser-integration);
  };
}
