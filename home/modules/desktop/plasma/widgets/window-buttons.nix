{ lib, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };
in
{
  options.hkk.plasma.widgets.windowButtons = {
    name = option types.str;

    config.Appearance = {
      widgetElements = option types.str;
      widgetHorizontalAlignment = option types.int;
      widgetVerticalAlignment = option types.int;
      widgetFillWidth = option types.bool;

      widgetMargins = option types.ints.unsigned;
      widgetSpacing = option types.ints.unsigned;

      widgetButtonsIconsTheme = option types.str;
      widgetButtonsMargins = option types.ints.unsigned;
      widgetButtonsAspectRatio = option types.ints.positive;
      widgetButtonsAnimation = option types.ints.unsigned;

      widgetElementsDisabledMode = option types.str;
      widgetToolTipMode = option types.str;

      overrideElementsMaximized = option types.bool;
    };

    config.Behavior = {
      widgetActiveTaskSource = option types.str;
      widgetActiveTaskFilterByActivity = option types.bool;
      widgetActiveTaskFilterByScreen = option types.bool;
      widgetActiveTaskFilterByVirtualDesktop = option types.bool;
      widgetActiveTaskFilterNotMaximized = option types.bool;

      disableButtonsForNotHoveredWidget = option types.bool;
      widgetMouseAreaClickEnabled = option types.bool;
      widgetMouseAreaWheelEnabled = option types.bool;
    };
  };

  config.hkk.plasma.widgets.windowButtons = {
    name = lib.mkDefault "com.github.antroids.application-title-bar";

    config.Appearance = {
      widgetElements = lib.mkDefault "windowMinimizeButton,windowMaximizeButton,windowCloseButton";
      widgetHorizontalAlignment = lib.mkDefault 2;
      widgetVerticalAlignment = lib.mkDefault 128;
      widgetFillWidth = lib.mkDefault false;

      widgetMargins = lib.mkDefault 1;
      widgetSpacing = lib.mkDefault 2;

      widgetButtonsIconsTheme = lib.mkDefault "Breeze";
      widgetButtonsMargins = lib.mkDefault 5;
      widgetButtonsAspectRatio = lib.mkDefault 100;
      widgetButtonsAnimation = lib.mkDefault 100;

      widgetElementsDisabledMode = lib.mkDefault "Deactivated";
      widgetToolTipMode = lib.mkDefault "Always";

      overrideElementsMaximized = lib.mkDefault false;
    };

    config.Behavior = {
      widgetActiveTaskSource = lib.mkDefault "ActiveTask";
      widgetActiveTaskFilterByActivity = lib.mkDefault true;
      widgetActiveTaskFilterByScreen = lib.mkDefault true;
      widgetActiveTaskFilterByVirtualDesktop = lib.mkDefault true;
      widgetActiveTaskFilterNotMaximized = lib.mkDefault false;

      disableButtonsForNotHoveredWidget = lib.mkDefault false;
      widgetMouseAreaClickEnabled = lib.mkDefault false;
      widgetMouseAreaWheelEnabled = lib.mkDefault false;
    };
  };
}
