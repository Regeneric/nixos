{ config, lib, ... }:

let
  pictures = config.xdg.userDirs.pictures;
in
{
  programs.plasma = {
    spectacle.shortcuts = {
      launch                   = lib.mkDefault "Meta+Shift+Print";
      captureRectangularRegion = lib.mkDefault [
        "Print"
        "Meta+Shift+S"
      ];
    };

    configFile."spectaclerc" = {
      General = {
        autoSaveImage       = lib.mkDefault true;
        clipboardGroup      = lib.mkDefault "PostScreenshotCopyImage";
        useReleaseToCapture = lib.mkDefault true;
        rememberSelection   = lib.mkDefault "Never";
      };

      GuiConfig = {
        captureDelay            = lib.mkDefault 0;
        captureOnClick          = lib.mkDefault false;
        quitAfterSaveCopyExport = lib.mkDefault true;
      };

      ImageSave = {
        imageSaveLocation    = lib.mkDefault "file://${pictures}/Screenshots/";
        prefferedImageFormat = lib.mkDefault "PNG";
      };
    };
  };
}
