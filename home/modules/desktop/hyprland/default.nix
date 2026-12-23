{ lib, osConfig, ... }:

{
  wayland.windowManager.hyprland = {
    enable        = lib.mkDefault osConfig.programs.hyprland.enable;
    package       = null;
    portalPackage = null;

    settings = {
      config.input.kb_layout = lib.mkDefault osConfig.services.xserver.xkb.layout;

      bind = [
        {
          _args = [
            "SUPER + RETURN"
            (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("konsole")'')
          ];
        }
        {
          _args = [
            "SUPER + Q"
            (lib.generators.mkLuaInline "hl.dsp.window.close()")
          ];
        }
        {
          _args = [
            "SUPER + SHIFT + M"
            (lib.generators.mkLuaInline "hl.dsp.exit()")
          ];
        }
      ];
    };
  };
}