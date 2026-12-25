{ osConfig, config, lib, pkgs, ... }:

let
  cfg = config.hkk.dolphin.places;

  dirs = config.xdg.userDirs;
  home = config.home.homeDirectory;
  data = config.xdg.dataHome;

  file = "${data}/user-places.xbel";
  tmp  = "${data}/.hkk-places.tmp";

  bin  = "${pkgs.coreutils}/bin";
  exec = lib.hm.strings.escapeSystemdExecArgs;

  local = path: "file://" + lib.concatMapStringsSep "/" lib.strings.escapeURL (lib.splitString "/" path);

  urls = {
    home      = local home;
    desktop   = local dirs.desktop;
    documents = local dirs.documents;
    projects  = local dirs.projects;
    downloads = local dirs.download;
    music     = local dirs.music;
    pictures  = local dirs.pictures;
    videos    = local dirs.videos;
    trash     = "trash:/";
  };

  ramdisks     = lib.filterAttrs (_: d: d.enable) (osConfig.hkk.storage.ramdisks or {});
  ramdiskPlace = path: _:
    let
      label = lib.escapeXML path;
    in
    ''<place key="ramdisk:${label}" title="RAM Disk (${label})" icon="memory" url="${local path}"/>'';

  rules = pkgs.replaceVars ./places.xsl (
    lib.mapAttrs (
      name: url: lib.optionalString cfg.${name}.enable url
    ) urls // {
      legacy   = local "${home}/Projects";
      ramdisks = lib.concatMapAttrsStringSep "\n" ramdiskPlace ramdisks;
    }
  );
in
{
  options.hkk.dolphin.places = lib.mapAttrs (name: _: {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = !(builtins.elem name [
        "desktop"
        "download"
        "documents"
      ]);
    };
  }) urls;

  config.systemd.user.services.dolphin-places = lib.mkIf (osConfig.hkk.desktop.fileManager == "dolphin") {
    Unit = {
      Description = "Apply KDE Places";
      Before = [ "graphical-session-pre.target" ];
    };

    Service = {
      Type = "oneshot";
      UMask = "0077";

      ExecStart = [
        (exec [ "${bin}/mkdir" "-p" data ])
        (exec [ "${bin}/cp" "--update=none" ./places.xml file ])
        (exec [ "${pkgs.libxslt.bin}/bin/xsltproc" "--nonet" "-o" tmp rules file ])
        (exec [ "${bin}/mv" "-fT" tmp file ])
      ];
    };

    Install.WantedBy = [ "default.target" ];
  };
}
