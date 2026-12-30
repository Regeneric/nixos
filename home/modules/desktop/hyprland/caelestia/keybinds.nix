{ config, lib, pkgs, ... }:

let
  directory = "${config.xdg.userDirs.pictures}/Screenshots";
  filename  = "Screenshot_$(date +%Y-%m-%d_%H-%M-%S-%3N).png";

  global = name: ''hl.dsp.global("caelestia:${name}")'';

  bind = key: action: {
    _args = [ key (lib.generators.mkLuaInline action) ];
  };

  locked = key: action: {
    _args = [ key (lib.generators.mkLuaInline action) { locked = true; } ];
  };

  panel = name: label: {
    group = "Caelestia";
    action = global name;
    inherit label;
  };

  media = name: label: {
    group = "Multimedia";
    action = global name;
    locked = true;
    inherit label;
  };

  screenshot = target: edit: label:
    let
      mode = target
        + lib.optionalString edit " --edit"
        + lib.optionalString (!config.programs.caelestia.notifications.screenshots) " --quiet";
    in {
      group = "Screenshots";
      inherit label;
      action = ''hl.dsp.exec_cmd([[caelestia screenshot ${mode} --clipboard --save "${directory}/${filename}"]])'';
    };

  toBind = key: shortcut:
    (if shortcut.locked or false then locked else bind) key shortcut.action;

  shortcuts = {
    "SUPER + N"      = panel "sidebar"     "Toggle notification sidebar";
    "SUPER + D"      = panel "dashboard"   "Toggle dashboard";
    "SUPER + U"      = panel "utilities"   "Toggle utilities";
    "SUPER + K"      = panel "showall"     "Toggle launcher, dashboard and OSD";
    "CTRL + ALT + C" = panel "clearNotifs" "Clear all notifications";

    "XF86AudioPrev"  = media "mediaPrev"   "Previous track";
    "XF86AudioPlay"  = media "mediaToggle" "Play / pause";
    "XF86AudioPause" = media "mediaToggle" "Play / pause";
    "XF86AudioNext"  = media "mediaNext"   "Next track";
    "XF86AudioStop"  = media "mediaStop"   "Stop playback";

    "Print"                = screenshot "region" false "Save region and copy to clipboard";
    "SHIFT + Print"        = screenshot "screen" false "Save active monitor and copy to clipboard";
    "CTRL + Print"         = screenshot "region" true  "Edit region screenshot";
    "CTRL + SHIFT + Print" = screenshot "screen" true  "Edit active monitor screenshot";

    "SUPER + SHIFT + C" = {
      group = "Tools";
      label = "Pick a colour and copy its HEX value";
      action = ''hl.dsp.exec_cmd("${lib.getExe pkgs.hyprpicker} -a -f hex")'';
    };
  };
in
{
  config = lib.mkIf config.programs.caelestia.enable {
    home.packages = [ pkgs.wl-clipboard ];

    hkk.hyprland.shortcutLabels = lib.mapAttrs (_: shortcut: {
      inherit (shortcut) group label;
    }) shortcuts;

    wayland.windowManager.hyprland.settings.bind = [
      (bind "SUPER + space" (global "launcher"))
      (locked "XF86MonBrightnessUp"   (global "brightnessUp"))
      (locked "XF86MonBrightnessDown" (global "brightnessDown"))
      (bind "SUPER + L" (global "lock"))
      (bind "CTRL + ALT + Delete" (global "session"))
    ] ++ lib.mapAttrsToList toBind shortcuts;
  };
}