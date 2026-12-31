{ config, lib, osConfig, ... }:

let
  hypr    = config.wayland.windowManager.hyprland;
  desktop = osConfig.hkk.desktop;
  labels  = config.hkk.hyprland.shortcutLabels;

  entry = group: label: { inherit group label; };
  app   = entry "Applications";
  win   = entry "Windows";
  desk  = entry "Workspaces";
  audio = entry "Multimedia";

  actions = {
    "hl.dsp.exec_cmd(\"${desktop.terminal}\")"    = app "Terminal";
    "hl.dsp.exec_cmd(\"${desktop.fileManager}\")" = app "File manager";
    "hl.dsp.window.close()"  = win "Close window";
    "hl.dsp.window.drag()"   = win "Drag window";
    "hl.dsp.window.resize()" = win "Resize window";
    "hl.dsp.window.float({ action = \"toggle\" })" = win "Toggle floating";
    "hl.dsp.exit()" = entry "Session" "Exit session";
    "desks.empty"   = desk "First empty workspace pair";
    "hl.dsp.workspace.toggle_special(\"special\")" = desk "Toggle special workspace";
  };

  describe = expr:
    let
      match = pattern: builtins.match pattern expr;
      show  = match "desks[.]show[(]([0-9]+)[)]";
      move  = match "desks[.]move[(]([12]), ([0-9]+), (true|false)[)]";
      step  = match "desks[.]step[(](-?1)(, true)?[)]";
      ws    = match ".*workspace = \"?([+-]?[0-9]+|emptyn)\"?.*";
      dir   = match ''.*direction = "([a-z]+)".*'';
      at    = builtins.elemAt;
      has   = part: lib.hasInfix part expr;
      moveWindow = has "window.move";
    in
    if builtins.hasAttr expr actions then actions.${expr}
    else if show != null then desk "Switch both monitors to workspace ${at show 0}"
    else if move != null then desk (
      "Move to ${if at move 0 == "1" then "left" else "right"} workspace ${at move 1}"
      + lib.optionalString (at move 2 == "true") " and follow")
    else if step != null then desk (
      (if at step 1 == null then "Switch to " else "Move window to ")
      + (if at step 0 == "-1" then "previous workspace" else "next workspace"))
    else if ws != null then
      let
        n = at ws 0;
        target = if n == "emptyn" then "first empty workspace"
          else if n == "-1" then "previous workspace"
          else if n == "+1" then "next workspace"
          else "workspace ${n}";
      in desk ((if moveWindow then "Move window to " else "Switch to ") + target
        + lib.optionalString (moveWindow && !(has "follow = false")) " and follow")
    else if dir != null then win ((if moveWindow then "Move " else "Focus ") + at dir 0)
    else if has "wpctl set-mute" then audio (if has "SOURCE" then "Toggle microphone" else "Toggle speakers")
    else if has "wpctl set-volume" then audio (if has "%-" then "Volume down" else "Volume up")
    else if has "caelestia:brightnessUp" then audio "Brightness up"
    else if has "caelestia:brightnessDown" then audio "Brightness down"
    else if has "caelestia:session" then entry "Session" "Session menu"
    else if has "caelestia:lock" then entry "Session" "Lock screen"
    else if has "caelestia:launcher" then app "Launcher"
    else if has "caelestia screenshot" then entry "Screenshots" "Save region and copy to clipboard"
    else entry "Other" "Custom shortcut";

  row = b:
    let
      key  = builtins.head b._args;
      expr = builtins.unsafeDiscardStringContext ((builtins.elemAt b._args 1).expr or "");
    in {
      key = lib.concatStringsSep " + " (map (part:
        { "code:20" = "-"; "code:21" = "="; }.${part} or part
      ) (lib.splitString " + " key));
    } // (labels.${key} or (describe expr));

  # Per-device overrides use the same shortcut as the default binding.
  rows = map row (lib.filter (b:
    let opts = lib.attrByPath [ "device" "inclusive" ] false (lib.last b._args);
    in !opts
  ) (hypr.settings.bind or []));
in
{
  options.hkk.hyprland.shortcutLabels = lib.mkOption {
    type = lib.types.attrsOf (lib.types.attrsOf lib.types.str);
    default = {};
    description = "Group and label for shortcuts contributed by desktop modules.";
  };

  config = lib.mkIf hypr.enable {
    xdg.configFile."hkk/shortcuts.json".text =
      builtins.toJSON (lib.sort (a: b: a.group < b.group) rows);
  };
}