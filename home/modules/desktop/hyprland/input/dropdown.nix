{ config, lib, pkgs, ... }:

let
  key = "SUPER + grave";
  app = "hkk-dropdown";

  toggle = lib.generators.mkLuaInline ''
    function()
        local win = hl.get_window("class:^${app}$")
        if not win then
            hl.dispatch(hl.dsp.exec_cmd([[${pkgs.util-linux}/bin/flock -n -o "$XDG_RUNTIME_DIR/${app}.lock" ${lib.getExe pkgs.foot} --app-id=${app}]]))
            return
        end

        local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
        if not ws then return end

        if win.workspace and win.workspace.id == ws.id then
            hl.dispatch(hl.dsp.window.move({
                window = win, workspace = "special:dropdown", follow = false
            }))
            return
        end

        hl.dispatch(hl.dsp.window.move({ window = win, workspace = ws, follow = false }))
        hl.dispatch(hl.dsp.focus({ window = win }))
    end
  '';
in
{
  config = lib.mkIf config.wayland.windowManager.hyprland.enable {
    hkk.hyprland.shortcutLabels.${key} = {
      group = "Applications";
      label = "Toggle dropdown terminal";
    };

    wayland.windowManager.hyprland.settings = {
      bind = [
        { _args = [ key toggle ]; }
      ];

      window_rule = [
        {
          match.class = "^${app}$";
          float  = true;
          center = false;
          size   = "(monitor_w*0.72) (monitor_h*0.42)";
          move   = "((monitor_w-window_w)*0.5) (monitor_h*0.03)";
        }
      ];
    };
  };
}