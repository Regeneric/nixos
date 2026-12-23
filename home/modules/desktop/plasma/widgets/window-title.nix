{ lib, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };
in
{
  options.hkk.plasma.widgets.windowTitle = {
    name = option types.str;

    config.Appearance = {
      widgetElements = option types.str;
      widgetHorizontalAlignment = option types.int;
      widgetVerticalAlignment = option types.int;
      widgetFillWidth = option types.bool;

      windowTitleSource = option types.str;
      windowTitleFontSize = option types.ints.positive;
      windowTitleFontSizeMode = option types.str;
      windowTitleFontBold = option types.bool;
      windowTitleMaximumWidth = option types.ints.positive;
      windowTitleHorizontalAlignment = option types.str;
      windowTitleVerticalAlignment = option types.str;
      windowTitleHideEmpty = option types.bool;
      windowTitleUndefined = option types.str;

      overrideElementsMaximized = option types.bool;
    };

    config.Behavior = {
      widgetActiveTaskSource = option types.str;
      widgetActiveTaskFilterByActivity = option types.bool;
      widgetActiveTaskFilterByScreen = option types.bool;
      widgetActiveTaskFilterByVirtualDesktop = option types.bool;
      widgetActiveTaskFilterNotMaximized = option types.bool;

      widgetMouseAreaClickEnabled = option types.bool;
      widgetMouseAreaWheelEnabled = option types.bool;
      widgetMouseAreaLeftDragAction = option types.str;
      widgetMouseAreaLeftClickAction = option types.str;
      widgetMouseAreaLeftDoubleClickAction = option types.str;
      widgetMouseAreaLeftLongPressAction = option types.str;
      widgetMouseAreaMiddleClickAction = option types.str;
    };
  };

  config.hkk.plasma.widgets.windowTitle = {
    name = lib.mkDefault "com.github.antroids.application-title-bar";

    config.Appearance = {
      widgetElements = lib.mkDefault "windowTitle";
      widgetHorizontalAlignment = lib.mkDefault 4;
      widgetVerticalAlignment = lib.mkDefault 128;
      widgetFillWidth = lib.mkDefault false;

      windowTitleSource = lib.mkDefault "AppName";
      windowTitleFontSize = lib.mkDefault 11;
      windowTitleFontSizeMode = lib.mkDefault "FixedSize";
      windowTitleFontBold = lib.mkDefault false;
      windowTitleMaximumWidth = lib.mkDefault 640;
      windowTitleHorizontalAlignment = lib.mkDefault "Center";
      windowTitleVerticalAlignment = lib.mkDefault "Center";
      windowTitleHideEmpty = lib.mkDefault true;
      windowTitleUndefined = lib.mkDefault "";

      overrideElementsMaximized = lib.mkDefault false;
    };

    config.Behavior = {
      widgetActiveTaskSource = lib.mkDefault "ActiveTask";
      widgetActiveTaskFilterByActivity = lib.mkDefault true;
      widgetActiveTaskFilterByScreen = lib.mkDefault true;
      widgetActiveTaskFilterByVirtualDesktop = lib.mkDefault true;
      widgetActiveTaskFilterNotMaximized = lib.mkDefault false;

      widgetMouseAreaClickEnabled = lib.mkDefault true;
      widgetMouseAreaWheelEnabled = lib.mkDefault false;
      widgetMouseAreaLeftDragAction = lib.mkDefault "Window Move";
      widgetMouseAreaLeftClickAction = lib.mkDefault "";
      widgetMouseAreaLeftDoubleClickAction = lib.mkDefault "Window Maximize";
      widgetMouseAreaLeftLongPressAction = lib.mkDefault "";
      widgetMouseAreaMiddleClickAction = lib.mkDefault "";
    };
  };
}
