{ lib, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };
in
{
  options.hkk.plasma.widgets.separator = {
    name = option types.str;

    config.General = {
      syncDetach = option types.bool;
      syncId = option types.ints.unsigned;
      initialized = option types.bool;

      height = option (types.ints.between 1 100);
      fixedHeightEnabled = option types.bool;
      fixedHeight = option types.ints.positive;
      width = option types.ints.positive;

      leftMargin = option types.ints.unsigned;
      rightMargin = option types.ints.unsigned;
      radius = option types.ints.unsigned;

      lineColor = option types.str;
    };
  };

  config.hkk.plasma.widgets.separator = {
    name = lib.mkDefault "luisbocanegra.advanced_separator";

    config.General = {
      syncDetach = lib.mkDefault true;
      syncId = lib.mkDefault 0;
      initialized = lib.mkDefault true;

      height = lib.mkDefault 70;
      fixedHeightEnabled = lib.mkDefault false;
      fixedHeight = lib.mkDefault 22;
      width = lib.mkDefault 1;

      leftMargin = lib.mkDefault 6;
      rightMargin = lib.mkDefault 6;
      radius = lib.mkDefault 0;

      lineColor = lib.mkDefault (builtins.toJSON {
        enabled = true;
        sourceType = 1;
        systemColor = "textColor";
        systemColorSet = "Window";
        alpha = 0.4;
        saturationEnabled = false;
        lightnessEnabled = false;
      });
    };
  };
}
