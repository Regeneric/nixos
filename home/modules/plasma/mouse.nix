{ config, lib, ... }:

let
  cfg = config.programs.plasma.input.mouse;
in
{
  options.programs.plasma.input.mouse = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Apply default mouse settings.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.plasma.configFile."kcminputrc"."Libinput/Defaults/Pointer" = {
      PointerAccelerationProfile = lib.mkDefault 1;
      ScrollFactor               = lib.mkDefault 1.0;
      NaturalScroll              = lib.mkDefault false;
      LeftHanded                 = lib.mkDefault false;
      MiddleButtonEmulation      = lib.mkDefault false;
    };
  };
}
