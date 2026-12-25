{ config, lib, osConfig, pkgs, ... }:

let
  home = config.home.homeDirectory;
  dirs = config.xdg.userDirs;

  fileManagers = {
    dolphin = "org.kde.dolphin.desktop";
    thunar  = "thunar.desktop";
  };
in
{
  xdg = {
    configFile."mimeapps.list".force            = true;
    dataFile."applications/mimeapps.list".force = true;

    userDirs = {
      enable            = lib.mkDefault true;
      createDirectories = lib.mkDefault true;

      desktop           = lib.mkDefault "${home}/.local/share/desktop";
      documents         = lib.mkDefault "${home}/Documents";
      download          = lib.mkDefault "${home}/Downloads";
      pictures          = lib.mkDefault "${home}/Pictures";
      projects          = lib.mkDefault "${home}/Projects";

      music             = lib.mkDefault null;
      videos            = lib.mkDefault null;
      templates         = lib.mkDefault null;
      publicShare       = lib.mkDefault null;
    };

    mimeApps = {
      enable = lib.mkDefault true;

      defaultApplications = {
        "inode/directory" = lib.mkDefault [ fileManagers.${osConfig.hkk.desktop.fileManager} ];
      }
      // lib.optionalAttrs config.programs.brave.enable {
        "text/html"              = lib.mkDefault [ "brave-origin.desktop" ];
        "x-scheme-handler/http"  = lib.mkDefault [ "brave-origin.desktop" ];
        "x-scheme-handler/https" = lib.mkDefault [ "brave-origin.desktop" ];
      };
    };
  };

  home.activation.cleanupXdgUserDirectories = lib.mkIf dirs.enable (
    lib.hm.dag.entryAfter [ "createXdgUserDirectories" ] ''
      trashDirectory() {
        local dir="$HOME/$1"
        [[ -d "$dir" && ! -L "$dir" ]] || return 0
        ${pkgs.util-linux}/bin/mountpoint -q "$dir" && return 0

        run ${pkgs.glib.bin}/bin/gio trash -- "$dir"
      }

      ${lib.optionalString (dirs.desktop != "${home}/Desktop") "trashDirectory Desktop"}
      ${lib.optionalString (dirs.music == null)                "trashDirectory Music"}
      ${lib.optionalString (dirs.videos == null)               "trashDirectory Videos"}
      ${lib.optionalString (dirs.templates == null)            "trashDirectory Templates"}
      ${lib.optionalString (dirs.publicShare == null)          "trashDirectory Public"}
    ''
  );
}