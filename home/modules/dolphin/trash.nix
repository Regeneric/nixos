{ config, lib, osConfig, ... }:

let
  cfg    = config.hkk.trash;
  trash  = "${config.xdg.dataHome}/Trash";
  group  = lib.escape [ "/" ] trash;
  plasma = config.programs.plasma.enable;

  settings = {
    UseTimeLimit       = true;
    Days               = cfg.retentionDays;
    UseSizeLimit       = true;
    Percent            = cfg.maxSizePercent;
    LimitReachedAction = 1;
  };
in
{
  config = lib.mkIf (cfg.enable && osConfig.hkk.desktop.fileManager == "dolphin") {
    programs.plasma.configFile."ktrashrc".${group} = lib.mkIf plasma (
      lib.mapAttrs (_: lib.mkDefault) settings
    );

    xdg.configFile."ktrashrc" = lib.mkIf (!plasma) {
      force = true;
      text = lib.generators.toINI {} { ${trash} = settings; };
    };
  };
}