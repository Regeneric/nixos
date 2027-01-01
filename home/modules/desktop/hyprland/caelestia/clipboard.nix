{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;

  history = config.services.cliphist;
  mode    = cfg.clipboard.privateMode;
  enabled = history.enable && mode.enable;
  duration = if mode.timeout == 0 then "infinity" else "${toString mode.timeout}m";

  # Keep both watchers running so resuming does not re-read the last selection.
  store = pkgs.writeShellScript "cliphist-store" ''
    if test -d "$XDG_RUNTIME_DIR/hkk-private-clipboard"; then
      exit 0
    fi
    exec ${lib.getExe history.package} ${lib.escapeShellArgs history.extraOptions} store
  '';
  watch = args: lib.mkForce
    "${lib.getExe' history.clipboardPackage "wl-paste"} ${args}--watch ${store}";

  shortcuts = {
    "SUPER + V" = {
      action = ''hl.dsp.exec_cmd("caelestia clipboard pick")'';
      label  = "Clipboard history";
    };
    "SUPER + SHIFT + V" = {
      action = ''hl.dsp.exec_cmd("caelestia clipboard delete")'';
      label  = "Delete clipboard history entry";
    };
  } // lib.optionalAttrs enabled {
    "SUPER + CTRL + V" = {
      action = ''hl.dsp.global("caelestia:togglePrivateClipboard")'';
      label  = "Toggle private clipboard";
    };
  };

  bind = key: shortcut: {
    _args = [
      key
      (lib.generators.mkLuaInline shortcut.action)
    ];
  };
in
{
  options.programs.caelestia.clipboard.privateMode = {
    enable = lib.mkEnableOption "pause clipboard history from Quick toggles";
    timeout = lib.mkOption {
      type        = lib.types.ints.unsigned;
      default     = 15;
      description = "Minutes before history resumes. Zero keeps it paused until stopped or logged out.";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.cli.enable) {
    services.cliphist = {
      enable = lib.mkDefault true;
      systemdTargets = [ cfg.systemd.target ];
      extraOptions = lib.mkDefault [
        "-max-dedupe-search" "10"
        "-max-items" "50"
      ];
    };

    programs.caelestia.extraShellPatches = lib.mkIf enabled (lib.mkOrder 1900 [
      (pkgs.replaceVars ../../../../../patches/caelestia/private-clipboard.patch {
        notify    = lib.getExe' pkgs.libnotify "notify-send";
        systemctl = lib.getExe' pkgs.systemd "systemctl";
      })
    ]);

    systemd.user.services = lib.mkIf enabled {
      cliphist.Service.ExecStart = watch "";
      cliphist-images = lib.mkIf history.allowImages {
        Service.ExecStart = watch "--type image ";
      };

      hkk-private-clipboard = {
        Unit = {
          Description = "Pause clipboard history";
          PartOf      = [ cfg.systemd.target ];
        };
        Service = {
          RuntimeDirectory     = "hkk-private-clipboard";
          RuntimeDirectoryMode = "0700";
          ExecStart            = "${pkgs.coreutils}/bin/sleep ${duration}";
        };
      };
    };

    hkk.hyprland.shortcutLabels = lib.mkIf config.services.cliphist.enable (
      lib.mapAttrs (_: shortcut: {
        group = "Applications";
        inherit (shortcut) label;
      }) shortcuts
    );

    wayland.windowManager.hyprland.settings.bind = lib.mkIf config.services.cliphist.enable (
      lib.mapAttrsToList bind shortcuts
    );
  };
}
