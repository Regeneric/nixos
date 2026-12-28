{ local, urls, ramdisks }:
{ config, lib, osConfig, ... }:

let
  cfg = config.hkk.places;

  bookmark = name: title:
    lib.optional (cfg.${name}.enable && urls.${name} != "")
      "${urls.${name}} ${title}";

  bookmarks = lib.concatLists [
    (bookmark "documents" "Documents")
    (bookmark "projects"  "Projects")
    (bookmark "downloads" "Downloads")
    (bookmark "music"     "Music")
    (bookmark "pictures"  "Pictures")
    (bookmark "videos"    "Videos")
  ] ++ lib.mapAttrsToList (path: _: "${local path} RAM Disk (${path})") ramdisks;

  hidden = [ "computer:///" "recent:///" ]
    ++ lib.optional (lib.elem "x-gvfs-show" osConfig.fileSystems."/".options) "file:///"
    ++ lib.optional (!cfg.home.enable) urls.home
    ++ lib.optional (!cfg.desktop.enable && urls.desktop != "" && urls.desktop != urls.home) urls.desktop
    ++ lib.optional (!cfg.trash.enable) "trash:///";
in
{
  config = lib.mkIf (osConfig.hkk.desktop.fileManager == "thunar") {
    xdg.configFile."gtk-3.0/bookmarks" = {
      force = true;
      text  = lib.concatMapStrings (line: line + "\n") bookmarks;
    };

    xfconf.settings.thunar.hidden-bookmarks = hidden;
  };
}