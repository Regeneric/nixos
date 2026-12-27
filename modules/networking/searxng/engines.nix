{ lib, ... }:

{
  services.searx.settings.use_default_settings.engines.keep_only = lib.mkDefault [
    # General
    "brave"
    "duckduckgo"
    "google"
    "wikipedia"

    # Images
    "brave.images"
    "duckduckgo images"

    # Videos
    "brave.videos"
    "youtube"

    # News
    "brave.news"
    "duckduckgo news"

    # IT
    "nixos wiki"
    "arch linux wiki"
    "docker hub"
    "github"
    "gitlab"
    "stackoverflow"
    "superuser"
    "askubuntu"

    # Maps, music, science and files
    "openstreetmap"
    "bandcamp"
    "arxiv"
    "wikicommons.files"
  ];

  services.searx.settings.engines = lib.mkDefault [
    { name = "google";     disabled = true;  }    # Google is optional, accessed by !go
    { name = "gitlab";     disabled = false; }
    { name = "nixos wiki"; disabled = false; }

    {
      name       = "searchix";
      engine     = "xpath";
      shortcut   = "nix";
      categories = [ "it" ];
      disabled   = true;

      search_url    = "https://searchix.ovh/?query={query}&page={pageno}";
      paging        = true;
      results_xpath = "//div[@id='results']/table/tbody/tr";
      url_xpath     = "./td[1]/a/@href";
      title_xpath   = "./td[1]/a";
      content_xpath = "./td[2]";
    }
  ];
}