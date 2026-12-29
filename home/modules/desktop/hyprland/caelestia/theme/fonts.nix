{ config, lib, ... }:

let
  cfg = config.programs.caelestia;

  sans = "Google Sans Flex";
  mono = "JetBrainsMono Nerd Font Mono";
in
{
  config = lib.mkIf cfg.enable {
    fonts.fontconfig = {
      enable = lib.mkDefault true;

      configFile.caelestia = {
        enable   = true;
        priority = 40;

        settings.dir =
          "${cfg.package}/share/caelestia-shell/assets/google-sans-flex";
      };

      defaultFonts = {
        sansSerif = lib.mkDefault [ sans "Noto Sans" ];
        monospace = lib.mkDefault [ mono ];
      };
    };

    dconf.settings."org/gnome/desktop/interface" = {
      font-name           = lib.mkDefault "${sans} 11";
      monospace-font-name = lib.mkDefault "${mono} 12";
    };
  };
}