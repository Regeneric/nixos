{ config, lib, osConfig, pkgs, ... }:

let
  paperless = osConfig.networking.paperless or {};
  canImport = (paperless.enable or false) && paperless.user == config.home.username;
  python = pkgs.python3.withPackages (ps: [ ps.pillow ]);
  tools = with pkgs; [ coreutils zenity wl-clipboard ffmpeg-headless libnotify ];
  helper = pkgs.writeShellScript "thunar-action" ''
    export PATH=${lib.makeBinPath tools}:$PATH
    exec ${python}/bin/python3 -PsB ${./actions.py} "$@"
  '';

  roots = map (cfg: cfg.SUBVOLUME)
    (builtins.attrValues (osConfig.services.snapper.configs or {}));
  gtkPython = pkgs.python3.withPackages (ps: [ ps.pygobject3 ]);
  typelibs = with pkgs; [
    gtk3 glib gobject-introspection gdk-pixbuf pango harfbuzz cairo atk
  ];
  versions = pkgs.writeShellScript "thunar-versions" ''
    export GI_TYPELIB_PATH=${lib.makeSearchPathOutput "lib" "lib/girepository-1.0" typelibs}
    exec ${gtkPython}/bin/python3 -PsB ${./versions.py} "$1" ${lib.escapeShellArgs roots}
  '';

  extract = pkgs.writeShellScript "thunar-extract" ''
    export PATH=${lib.makeBinPath (with pkgs; [ bubblewrap coreutils zenity libnotify ])}:$PATH
    exec ${pkgs.python3}/bin/python3 -IB ${./extract.py} "$1"
  '';
  archives = formats [
    "zip" "tar" "tar.gz" "tgz" "tar.bz2" "tbz2" "tar.xz" "txz" "tar.zst" "tzst"
  ];

  files = "<audio-files/><image-files/><other-files/><text-files/><video-files/>";
  formats = extensions: lib.concatMapStringsSep ";" (ext: "*.${ext};*.${lib.toUpper ext}") extensions;
  images = formats [ "png" "jpg" "jpeg" "webp" ];
  docs = formats ([ "pdf" "png" "jpg" "jpeg" "webp" "tiff" "tif" "bmp" "gif" "heic" "txt" "csv" ]
    ++ lib.optionals (paperless.office.enable or false) [
      "doc" "docx" "xls" "xlsx" "ppt" "pptx" "odt" "ods" "odp" "rtf" "eml"
    ]);

  action = id: name: icon: types: patterns: command: ''
    <action>
      <name>${name}</name>
      <unique-id>${id}</unique-id>
      <icon>${icon}</icon>
      <command>${lib.escapeXML command}</command>
      <description>${name}</description>
      <patterns>${patterns}</patterns>
      ${types}
    </action>
  '';
in
{
  config = lib.mkIf (osConfig.hkk.desktop.fileManager == "thunar") {
    xdg.configFile."Thunar/uca.xml".force = true;
    xdg.configFile."Thunar/uca.xml".text = ''
      <?xml version="1.0" encoding="UTF-8"?>
      <actions>
    '' + lib.concatStrings ([
      (action "1798468521399906-1" "Open Terminal Here" "utilities-terminal" "<startup-notify/><directories/>" "*"
        "exo-open --working-directory %f --launch TerminalEmulator")
      (action "hkk-path" "Copy absolute path" "edit-copy" (files + "<directories/>") "*"
        "${helper} path %F")
      (action "hkk-sha256" "Calculate checksum" "document-properties" files "*"
        "${helper} sha256 %F")
      (action "hkk-extract" "Secure extract" "package-x-generic"
        "<other-files/><range>1-1</range>" archives "${extract} %f")
      (action "hkk-image" "Convert image…" "image-x-generic" "<image-files/>" images
        "${helper} convert %F")
      (action "hkk-clean" "Remove metadata" "edit-clear" "<image-files/>" images
        "${helper} clean %F")
      (action "hkk-video" "Compress video" "video-x-generic" "<video-files/>" "*"
        "${helper} compress %F")
      (action "hkk-audio" "Extract audio" "audio-x-generic" "<video-files/>" "*"
        "${helper} audio %F")
    ] ++ lib.optional (roots != [])
      (action "hkk-versions" "Previous versions" "document-open-recent"
        (files + "<directories/><range>1-1</range>") "*" "${versions} %f")
      ++ lib.optional (config.programs.vscodium.enable or false)
      (action "hkk-codium" "Open in VSCodium" "vscodium" "<directories/>" "*"
        "codium %F")
      ++ lib.optional canImport
      (action "hkk-paperless" "Send to Paperless" "document-send" files docs
        "${helper} paperless ${lib.escapeShellArg paperless.mount} %F")
    ) + "</actions>\n";
  };
}