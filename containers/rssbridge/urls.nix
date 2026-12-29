{ lib, bridge }:

let
  web    = import ./web.nix bridge;
  scheme = if bridge.https then "https" else "http";
  base   = "${scheme}://${web.domain}/?action=display";

  feed = name: params:
    let
      query = lib.concatMapAttrsStringSep "&"
        (key: value: "${key}=${lib.strings.escapeURL (toString value)}")
        params;
    in
    "${base}&bridge=${name}&${query}&format=Atom";
in
{
  steamAppNews    = appid:  feed "SteamAppNews" { inherit appid; };
  steamWishlist   = userid: feed "Steam" { inherit userid; };

  reddit          = subreddit: feed "Reddit" { r = subreddit; };

  githubSearch    = query:    feed "GithubSearch" { s = query; };
  githubTrending  = language: feed "GithubTrending" { inherit language; };

  youtubeChannel  = id:    feed "Youtube" { c = id; };
  youtubePlaylist = id:    feed "Youtube" { p = id; };
  youtubeSearch   = query: feed "Youtube" { s = query; };
}