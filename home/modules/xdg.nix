{ config, lib, ... }: 

let
  home = config.home.homeDirectory;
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
        "inode/directory" = lib.mkDefault [ "org.kde.dolphin.desktop" ];
      }
      // lib.optionalAttrs config.programs.brave.enable {
        "text/html"              = lib.mkDefault [ "brave-origin.desktop" ];
        "x-scheme-handler/http"  = lib.mkDefault [ "brave-origin.desktop" ];
        "x-scheme-handler/https" = lib.mkDefault [ "brave-origin.desktop" ];
      };
    };
  };
}
