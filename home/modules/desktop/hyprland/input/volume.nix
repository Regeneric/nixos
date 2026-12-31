volumeKeys:
{ config, lib, ... }:

let
  volume  = config.hkk.hyprland.volume;
  percent = lib.types.ints.between 1 100;

  defaultKeys = volumeKeys volume.defaultStep (
    { repeating = true; } // lib.optionalAttrs (volume.devices != {}) {
      device = { inclusive = false; list = builtins.attrNames volume.devices; };
    }
  );

  deviceKeys = name: settings: volumeKeys settings.step {
    repeating = settings.repeating;
    device     = { inclusive = true; list = [ name ]; };
  };
in
{
  options.hkk.hyprland.volume = {
    defaultStep = lib.mkOption {
      type        = percent;
      default     = 5;
      description = "Volume step in percent for unlisted input devices.";
    };

    devices = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options     = {
          step      = lib.mkOption { type = percent; };
          repeating = lib.mkOption { type = lib.types.bool; default = true; };
        };
      });

      default     = {};
      description = "Volume controls by input device name from hyprctl devices.";
    };
  };

  config.wayland.windowManager.hyprland.settings.bind =
    lib.mkIf config.wayland.windowManager.hyprland.enable (
      defaultKeys ++ lib.concatLists (lib.mapAttrsToList deviceKeys volume.devices)
    );
}
