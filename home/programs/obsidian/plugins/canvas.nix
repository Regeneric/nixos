{ lib, ... }:

{
  name   = "canvas";
  enable = lib.mkDefault true;

  settings = {
    newFileLocation        = lib.mkDefault "current";
    newFileFolderPath      = lib.mkDefault "";
    defaultWheelBehavior   = lib.mkDefault "zoom";
    defaultModDragBehavior = lib.mkDefault "menu";
    cardLabelVisibility    = lib.mkDefault "always";
    snapToGrid             = lib.mkDefault true;
    snapToObjects          = lib.mkDefault true;
    zoomBreakpoint         = lib.mkDefault 0;
  };
}
