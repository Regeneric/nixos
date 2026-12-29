searchix:
{ lib, ... }:

let
  # Use local Searchix instance if available
  searchixURL = if searchix == null then "https://searchix.ovh" else searchix.baseURL;
in
{
  services.searx.settings.use_default_settings.engines.keep_only = lib.mkDefault [
    # General
    "brave"
    "duckduckgo"
    "google"
    "wikipedia"
    "yahoo"
    "bing"
    "wiby"
    "yep"
    "marginalia"
    "mojeek"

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
    "boardreader"

    # Maps, music, science and files
    "openstreetmap"
    "bandcamp"
    "arxiv"
    "wikicommons.files"
  ];

  services.searx.settings.engines = lib.mkDefault [
    { name = "google";         disabled = false; }
    { name = "yahoo";          disabled = false; }
    { name = "bing";           disabled = false; }
    { name = "brave";          disabled = false; }
    { name = "yep";            disabled = false; }
    { name = "gitlab";         disabled = false; }
    { name = "nixos wiki";     disabled = false; }
    { name = "wikipedia";      disabled = false; }
    { name = "openstreetmap";  disabled = false; }


    { 
      name       = "marginalia";
      categories = [ "indie" ];
      disabled   = false;  
    }

    { 
      name       = "mojeek";
      categories = [ "indie" ];
      disabled   = false;  
    }

    {
      name       = "wiby";
      categories = [ "indie" ];
      disabled   = false;
    }


    {
      name       = "boardreader";
      categories = [ "it" ];
      disabled   = false;    # !boa or !it for the whole category
    }

    {
      name       = "searchix";
      engine     = "xpath";
      shortcut   = "nix";
      categories = [ "it" ];
      disabled   = true;    # !nix or !it for the whole category

      search_url    = "${searchixURL}/?query={query}&page={pageno}";
      paging        = true;
      results_xpath = "//div[@id='results']/table/tbody/tr";
      url_xpath     = "./td[1]/a/@href";
      title_xpath   = "./td[1]/a";
      content_xpath = "./td[2]";
    }
  ];
}