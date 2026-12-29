pair:
{ config, lib, ... }:

let
  count = 10;
  bind = keys: action: {
    _args = [ keys (lib.generators.mkLuaInline action) ];
  };

  numbered = lib.concatMap (n:
    let
      key = if n == 10 then "0" else toString n;
      ws = toString n;
    in [
      (bind "ALT + SHIFT + ${key}"          "desks.show(${ws})")
      (bind "SUPER + ${key}"                "desks.move(1, ${ws}, false)")
      (bind "SUPER + SHIFT + ${key}"        "desks.move(1, ${ws}, true)")
      (bind "SUPER + CTRL + ${key}"         "desks.move(2, ${ws}, false)")
      (bind "SUPER + CTRL + SHIFT + ${key}" "desks.move(2, ${ws}, true)")
    ]
  ) (lib.range 1 count);

  rules = monitor: offset: map (n: {
    inherit monitor;
    workspace  = toString (offset + n);
    default    = n == 1;
    persistent = true;
  }) (lib.range 1 count);
in
{
  config = lib.mkIf config.wayland.windowManager.hyprland.enable {
    hkk.hyprland.workspacePairCount = count;

    hkk.hyprland.workspaceBinds = numbered ++ [
      (bind "SUPER + CTRL + Left"          "desks.step(-1)")
      (bind "SUPER + CTRL + Right"         "desks.step(1)")
      (bind "SUPER + CTRL + N"             "desks.empty")
      (bind "SUPER + CTRL + SHIFT + Left"  "desks.step(-1, true)")
      (bind "SUPER + CTRL + SHIFT + Right" "desks.step(1, true)")
    ];

    wayland.windowManager.hyprland = {
      extraLuaFiles."hkk.desks" = {
        content  = ./workspaces.lua;
        autoLoad = true;
      };

      settings = {
        desks._var = lib.generators.mkLuaInline
          ''require("hkk.desks")(${builtins.toJSON pair.left}, ${builtins.toJSON pair.right}, ${toString count})'';
        workspace_rule = rules pair.left 0 ++ rules pair.right count;
      };
    };
  };
}