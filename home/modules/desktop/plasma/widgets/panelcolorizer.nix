{ lib, ... }:

let
  inherit (lib) mkOption types;
  option = type: mkOption { inherit type; };

  widgetOptions = {
    name = option types.str;

    config.General = {
      isEnabled = option types.bool;
      hideWidget = option types.bool;
      enableDebug = option types.bool;
      enableDBusService = option types.bool;
      animatePropertyChanges = option types.bool;
      animationDuration = option types.ints.unsigned;
      blacklistSpacers = option types.bool;
      islandsEnabled = option types.bool;
      islandSeparatorPairing = option types.bool;
      presetAutoloading = option types.str;
      globalSettings = option types.str;
    };
  };

  common = {
    name = lib.mkDefault "luisbocanegra.panel.colorizer";

    config.General = {
      isEnabled = lib.mkDefault true;
      hideWidget = lib.mkDefault true;
      enableDebug = lib.mkDefault false;
      enableDBusService = lib.mkDefault true;
      animatePropertyChanges = lib.mkDefault false;
      animationDuration = lib.mkDefault 250;
      blacklistSpacers = lib.mkDefault true;
      islandsEnabled = lib.mkDefault false;
      islandSeparatorPairing = lib.mkDefault false;
      presetAutoloading = lib.mkDefault "{}";
    };
  };

  backgroundColor = {
    enabled = true;
    sourceType = 1;
    systemColor = "backgroundColor";
    systemColorSet = "Window";
    alpha = 1.0;
    saturationEnabled = false;
    lightnessEnabled = false;
  };

  borderColor = {
    enabled = false;
    sourceType = 1;
    systemColor = "textColor";
    systemColorSet = "Window";
    alpha = 0.45;
    saturationEnabled = false;
    lightnessEnabled = false;
  };

  corners = radius: {
    topLeft = radius;
    topRight = radius;
    bottomLeft = radius;
    bottomRight = radius;
  };

  noShadow = {
    background.enabled = false;
    foreground.enabled = false;
  };

  nativePanel = {
    background = {
      enabled = false;
      opacity = 0.0;
      shadow = false;
    };

    floatingDialogs = false;
    floatingDialogsAllowOverride = false;
  };

in
{
  options.hkk.plasma.widgets.panelcolorizer = {
    top = widgetOptions;
    bottom = widgetOptions;
  };

  config.hkk.plasma.widgets.panelcolorizer = {
    top = lib.recursiveUpdate common {
      config.General.globalSettings = lib.mkDefault (builtins.toJSON {
        inherit nativePanel;

        panel.normal = {
          enabled = true;
          blurBehind = false;

          inherit backgroundColor;

          foregroundColor.enabled = false;

          radius = {
            enabled = false;
            corner = corners 0;
          };

          border.enabled = false;
          margin.enabled = false;
          padding.enabled = false;
          shadow = noShadow;
        };

        widgets.normal.enabled = false;
        trayWidgets.normal.enabled = false;
      });
    };

    bottom = lib.recursiveUpdate common {
      config.General.globalSettings = lib.mkDefault (builtins.toJSON {
        inherit nativePanel;

        panel.normal.enabled = false;

        widgets.normal = {
          enabled = true;
          blurBehind = false;
          spacing = 12;

          inherit backgroundColor;

          foregroundColor.enabled = false;

          radius = {
            enabled = true;
            corner = corners 12;
          };

          margin = {
            enabled = true;
            side = {
              left = 10;
              right = 10;
              top = 0;
              bottom = 0;
            };
          };

          border = {
            enabled = true;
            customSides = false;
            width = 1;
            color = borderColor;
          };

          shadow = noShadow;
        };

        trayWidgets.normal.enabled = false;
      });
    };
  };
}
