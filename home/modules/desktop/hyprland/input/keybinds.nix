{ config, lib, osConfig, ... }:

let
  desktop = osConfig.hkk.desktop;
  hypr    = config.wayland.windowManager.hyprland;

  bind = keys: action: {
    _args = [ keys (lib.generators.mkLuaInline action) ];
  };

  mouseBind = keys: action: {
    _args = [ keys (lib.generators.mkLuaInline action) { mouse = true; } ];
  };

  resize = keys: x: y: label: { inherit keys x y label; };
  resizeBinds = [
    (resize "SUPER + code:20"         (-100) 0      "Decrease window width")
    (resize "SUPER + code:21"         100    0      "Increase window width")
    (resize "SUPER + SHIFT + code:20" 0      (-100) "Decrease window height")
    (resize "SUPER + SHIFT + code:21" 0      100    "Increase window height")
  ];

  resizeBind = b: bind b.keys
    "hl.dsp.window.resize({ x = ${toString b.x}, y = ${toString b.y}, relative = true })";

  workspaceBinds = lib.concatMap (id:
    let
      key = if id == 10 then "0" else toString id;
      ws  = toString id;
    in [
      (bind "ALT + SHIFT + ${key}"   "hl.dsp.focus({ workspace = ${ws} })")                          # Go to desktop N
      (bind "SUPER + SHIFT + ${key}" "hl.dsp.window.move({ workspace = ${ws} })")                    # Move window to desktop N and follow it
      (bind "SUPER + ${key}"         "hl.dsp.window.move({ workspace = ${ws}, follow = false })")    # Move window to desktop N and don't follow it
    ]
  ) (lib.range 1 10);
in
{
  options.hkk.hyprland.workspaceBinds = lib.mkOption {
    type = lib.types.listOf lib.types.attrs;
    description = "Workspace shortcuts for the active Hyprland layout.";
    default = [
      # Workspaces
      (bind "SUPER + CTRL + Left"  ''hl.dsp.focus({ workspace = "-1" })'')        # Go to previous desktop
      (bind "SUPER + CTRL + Right" ''hl.dsp.focus({ workspace = "+1" })'')        # Go to next desktop
      (bind "SUPER + CTRL + N"     ''hl.dsp.focus({ workspace = "emptyn" })'')    # Go to desktop N

      # Move windows between workspaces
      (bind "SUPER + CTRL + SHIFT + Left"  ''hl.dsp.window.move({ workspace = "-1" })'')    # Move window to previous desktop
      (bind "SUPER + CTRL + SHIFT + Right" ''hl.dsp.window.move({ workspace = "+1" })'')    # Move window to next desktop
    ] ++ workspaceBinds;
  };

  config.hkk.hyprland.shortcutLabels = lib.mkIf hypr.enable (
    builtins.listToAttrs (map (b: lib.nameValuePair b.keys {
      group = "Windows";
      inherit (b) label;
    }) resizeBinds)
  );

  config.wayland.windowManager.hyprland.settings.bind = lib.mkIf hypr.enable ([
    # Applications
    (bind "CTRL + ALT + T" ''hl.dsp.exec_cmd("${desktop.terminal}")'')       # Terminal
    (bind "CTRL + ALT + F" ''hl.dsp.exec_cmd("${desktop.fileManager}")'')    # File Manager

    # Window and session
    (bind "SUPER + Q" "hl.dsp.window.close()")
    (bind "SUPER + SHIFT + M" "hl.dsp.exit()")

    # Special workspace
    (bind "ALT + SHIFT + T" "hl.dsp.workspace.toggle_special(\"special\")")

    # Floating and mouse controls
    (bind "SUPER + ALT + space" "hl.dsp.window.float({ action = \"toggle\" })")   # Switch between tiled and floating window
    (mouseBind "SUPER + mouse:272" "hl.dsp.window.drag()")              # Super + LMB - move floating window
    (mouseBind "SUPER + mouse:273" "hl.dsp.window.resize()")            # Super + RMB - resize floating window

    # Focus windows
    (bind "SUPER + Left"  ''hl.dsp.focus({ direction = "left" })'')     # Focus on left window
    (bind "SUPER + Right" ''hl.dsp.focus({ direction = "right" })'')    # Focus on right window
    (bind "SUPER + Up"    ''hl.dsp.focus({ direction = "up" })'')       # Focus on top window
    (bind "SUPER + Down"  ''hl.dsp.focus({ direction = "down" })'')     # Focus on bottom window

    # Move windows
    (bind "SUPER + SHIFT + Left"  ''hl.dsp.window.move({ direction = "left" })'')     # Move window to the left
    (bind "SUPER + SHIFT + Right" ''hl.dsp.window.move({ direction = "right" })'')    # Move window to the righ
    (bind "SUPER + SHIFT + Up"    ''hl.dsp.window.move({ direction = "up" })'')       # Move window to the top
    (bind "SUPER + SHIFT + Down"  ''hl.dsp.window.move({ direction = "down" })'')     # Move window to the bottom
  ] ++ map resizeBind resizeBinds ++ config.hkk.hyprland.workspaceBinds);
}