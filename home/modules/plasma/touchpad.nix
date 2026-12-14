{ config, lib, ... }:

let
  cfg = config.programs.plasma.input.laptop;

  deviceType = lib.types.submodule {
    options = {
      name = lib.mkOption {
        type = lib.types.str;
      };

      vendorId = lib.mkOption {
        type = lib.types.str;
      };

      productId = lib.mkOption {
        type = lib.types.str;
      };
    };
  };
in
{
  options.programs.plasma.input.laptop = {
    enable = lib.mkEnableOption "Laptop input configuration";

    touchpad = lib.mkOption {
      type    = lib.types.nullOr deviceType;
      default = null;
    };

    trackpoint = lib.mkOption {
      type    = lib.types.nullOr deviceType;
      default = null;
    };
  };

  config = lib.mkIf cfg.enable {
    programs.plasma.input = {
      touchpads = lib.optional (cfg.touchpad != null) {
        inherit (cfg.touchpad) name vendorId productId;

        enable                = lib.mkDefault true;
        pointerSpeed          = lib.mkDefault 0.0;
        accelerationProfile   = lib.mkDefault "none";
        naturalScroll         = lib.mkDefault true;
        scrollSpeed           = lib.mkDefault 1.0;
        leftHanded            = lib.mkDefault false;
        middleButtonEmulation = lib.mkDefault false;
        tapToClick            = lib.mkDefault true;
        twoFingerTap          = lib.mkDefault "rightClick";
        tapAndDrag            = lib.mkDefault true;
        tapDragLock           = lib.mkDefault false;
        disableWhileTyping    = lib.mkDefault true;
        scrollMethod          = lib.mkDefault "twoFingers";
        rightClickMethod      = lib.mkDefault "twoFingers";
      };

      mice = lib.optional (cfg.trackpoint != null) {
        inherit (cfg.trackpoint) vendorId productId;

        name                  = lib.escape [ "/" ] cfg.trackpoint.name;
        enable                = lib.mkDefault true;
        acceleration          = lib.mkDefault 0.0;
        accelerationProfile   = lib.mkDefault "none";
        naturalScroll         = lib.mkDefault false;
        scrollSpeed           = lib.mkDefault 1.0;
        leftHanded            = lib.mkDefault false;
        middleButtonEmulation = lib.mkDefault false;
      };
    };
  };
}
