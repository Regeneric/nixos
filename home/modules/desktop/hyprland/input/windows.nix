{ config, lib, ... }:

let
  shortcut  = label: action: { inherit label action; };
  workspace = label: action: { inherit label action; group = "Workspaces"; };

  shortcuts = {
    "SUPER + F" = shortcut "Toggle fullscreen"
      ''hl.dsp.window.fullscreen({ mode = "fullscreen" })'';

    "SUPER + ALT + F" = shortcut "Toggle maximization"
      ''hl.dsp.window.fullscreen({ mode = "maximized" })'';

    "SUPER + P" = shortcut "Toggle pin on floating window"
      "hl.dsp.window.pin()";

    "CTRL + SUPER + Backslash" = shortcut "Center floating window"
      "hl.dsp.window.center()";

    "CTRL + SUPER + ALT + Backslash" = shortcut "Resize and center floating window"
      "windowActions.normalize";

    "SUPER + ALT + Backslash" = shortcut "Picture-in-picture"
      "windowActions.pip";

    "SUPER + comma" = shortcut "Toggle window group"
      "hl.dsp.group.toggle()";

    "SUPER + Tab" = shortcut "Next window in group"
      "hl.dsp.group.next()";

    "SUPER + SHIFT + Tab" = shortcut "Previous window in group"
      "hl.dsp.group.prev()";

    "SUPER + ALT + Left" = shortcut "Add window to group on the left"
      ''hl.dsp.window.move({ into_group = "l" })'';

    "SUPER + ALT + Right" = shortcut "Add window to group on the right"
      ''hl.dsp.window.move({ into_group = "r" })'';

    "SUPER + ALT + Up" = shortcut "Add window to group above"
      ''hl.dsp.window.move({ into_group = "u" })'';

    "SUPER + ALT + Down" = shortcut "Add window to group below"
      ''hl.dsp.window.move({ into_group = "d" })'';

    "SUPER + SHIFT + comma" = shortcut "Remove window from group"
      "hl.dsp.window.move({ out_of_group = true })";

    "SUPER + T" = workspace "Send window to special workspace"
      ''hl.dsp.window.move({ workspace = "special:special", follow = false })'';

    "SUPER + SHIFT + T" = workspace "Return window to current workspace"
      ''hl.dsp.window.move({ workspace = "m+0", follow = true })'';
  };
in
{
  config = lib.mkIf config.wayland.windowManager.hyprland.enable {
    hkk.hyprland.shortcutLabels = lib.mapAttrs (_: s: {
      group = s.group or "Windows";
      inherit (s) label;
    }) shortcuts;

    wayland.windowManager.hyprland = {
      extraLuaFiles."hkk.windows" = {
        content  = ./windows.lua;
        autoLoad = true;
      };

      settings = {
        windowActions._var = lib.generators.mkLuaInline ''require("hkk.windows")'';

        bind = lib.mapAttrsToList (key: s: {
          _args = [ key (lib.generators.mkLuaInline s.action) ];
        }) shortcuts;
      };
    };
  };
}