{ config, lib, pkgs, ... }:

let
  cfg = config.programs.plasma.display;
  
  settings = lib.concatLists (
    lib.mapAttrsToList (output: options:
      lib.mapAttrsToList (key: value:
        "output.${output}.${key}.${value}"
      ) options
    ) cfg.outputs
  );
in
{
  options.programs.plasma.display = {
    enable = lib.mkOption {
      type        = lib.types.bool;
      default     = true;
      description = "Apply declarative display settings.";
    };

    outputs = lib.mkOption {
      type        = lib.types.attrsOf (lib.types.attrsOf lib.types.str);
      default     = {};
      description = "Display settings for individual outputs.";
    };
  };

  config = lib.mkIf (config.programs.plasma.enable && cfg.enable && settings != []) {
    systemd.user.services.hkk-display = {
      Unit = {
        Description = "Apply display settings";
        PartOf      = [ "graphical-session.target" ];
        After       = [ "plasma-kwin_wayland.service" ];
      };

      Service = {
        Type            = "oneshot";
        RemainAfterExit = true;
        ExecStart       = lib.escapeShellArgs (
          [ (lib.getExe pkgs.kdePackages.libkscreen) ] ++ settings
        );
      };

      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
