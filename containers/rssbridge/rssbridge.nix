web:
{ lib, ... }:

{
  services.rss-bridge = {
    enable      = true;
    virtualHost = web.domain;

    config = {
      system.enabled_bridges = lib.mkDefault [
        "GithubTrending"
        "GithubSearch"
        "SteamAppNews"
        "Reddit"
        "Steam"
        "Youtube"
      ];

      cache.type = "file";
      FileCache.enable_purge = true;
    };
  };

  services.phpfpm.pools.rss-bridge.settings = {
    pm                        = "ondemand";
    "pm.max_children"         = 4;
    "pm.process_idle_timeout" = "15s";
  };
}