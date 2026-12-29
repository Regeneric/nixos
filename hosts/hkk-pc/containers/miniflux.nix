{ config, lib, ... }:

let
  bridge = config.networking.rssbridge;
  rss    = import ../../../containers/rssbridge/urls.nix { inherit lib bridge; };
in
{
  networking.miniflux = {
    enable = true;
    https  = true;

    feeds = {
      "Linux" = {
        "NixOS" = "https://nixos.org/blog/announcements-rss.xml";
      };

      "Cybersecurity" = {
        "Niebezpiecznik"         = "https://feeds.feedburner.com/niebezpiecznik";
        "Zaufana Trzecia Strona" = "https://zaufanatrzeciastrona.pl/feed.xml";
        "CERT Polska"            = "https://cert.pl/en/rss.xml";
      };

      "News" = {
        # "Sejm - Aktualności" = "https://www.sejm.gov.pl/rss.nsf/feed.xsp?symbol=NEWS";
        "TVN24"            = "https://tvn24.pl/najnowsze.xml";
        "Polsat News"      = "https://www.polsatnews.pl/rss/wszystkie.xml";
        "BBC News - World" = "https://feeds.bbci.co.uk/news/world/rss.xml";
        "Euronews"         = "https://www.euronews.com/rss";
        "Wirtualna Polska" = "http://wiadomosci.wp.pl/rss.xml";
      };
    } // lib.optionalAttrs bridge.enable {
      "Gaming" = {
        "Counter-Strike 2" = rss.steamAppNews 730;
        "Arma 3"           = rss.steamAppNews 107410;
        "Arma Reforger"    = rss.steamAppNews 1874880;
      };

      "YouTube" = {
        "SciFun"        = rss.youtubeChannel "UCWTA5Yd0rAkQt5-9etIFoBA";
        "BeamBuddy"     = rss.youtubeChannel "UCTPQU7wiEr423xqD-2yJRBQ";
        "Mentour Pilot" = rss.youtubeChannel "UCwpHKudUkP5tNgmMdexB3ow";
      };

      # "Reddit" = {
      #   "Reddit - NixOS"      = rss.reddit "NixOS";
      #   "Reddit - World News" = rss.reddit "anime_titties";
      #   "Reddit - Linux"      = rss.reddit "linux";
      # };
    };
  };
}