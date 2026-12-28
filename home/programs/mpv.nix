{ config, lib, pkgs, ... }:

{
  config = lib.mkIf config.programs.mpv.enable {
    programs.mpv = {
      scripts = with pkgs.mpvScripts; [
        mpris
        uosc
        thumbfast
      ];

      config = {
        vo                    = lib.mkDefault "gpu-next";
        gpu-context           = lib.mkDefault "auto";
        hwdec                 = lib.mkDefault "auto-safe";
        osc                   = false;
        osd-bar               = false;
        save-position-on-quit = lib.mkDefault true;
      };

      scriptOpts.uosc.border_radius = lib.mkDefault 10;
    };

    xdg.mimeApps.defaultApplications = lib.genAttrs [
      "video/x-matroska"
      "video/mp4"
      "video/webm"
      "video/quicktime"
      "video/x-msvideo"
      "video/x-m4v"
      "video/mpeg"
      "video/mp2t"
    ] (_: lib.mkDefault [ "mpv.desktop" ]);
  };
}