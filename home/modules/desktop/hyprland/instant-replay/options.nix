{ lib, config, osConfig, ... }:

let
  inherit (lib) types;
  cfg      = config.hkk.desktop.instantReplay;
  opt      = type: default: lib.mkOption { inherit type default; };
  names    = opt (types.attrsOf (types.strMatching "[a-zA-Z0-9_-]+")) {};
  seconds  = types.ints.between 2 86400;
  shortcut = types.nonEmptyStr;

  normalize = key: lib.concatStringsSep "+" (lib.sort builtins.lessThan
    (lib.splitString "+" (lib.replaceStrings [ " " ] [ "" ] (lib.toUpper key))));

  keys = map (b: normalize (builtins.head b._args))
    config.wayland.windowManager.hyprland.settings.bind;

  replayKeys = with cfg.shortcuts; map normalize
    ([ toggleBuffer toggleRecording ] ++ builtins.attrNames save);
in
{
  options.hkk.desktop.instantReplay = {
    enable     = lib.mkEnableOption "Instant Replay";
    autoStart  = opt types.bool true;
    stopOnLock = opt types.bool true;
    monitor    = lib.mkOption { type = types.nonEmptyStr; };
    directory  = lib.mkOption { type = types.strMatching "/.+"; };

    buffer.duration = opt seconds 90;
    buffer.storage  = opt (types.enum [ "ram" "disk" ]) "ram";

    video = {
      format  = opt (types.enum [ "mkv" "mp4" ]) "mkv";
      codec   = opt (types.enum [ "av1" "hevc" "h264" ]) "av1";
      fps     = opt types.ints.positive 60;
      bitrate = opt types.ints.positive 30000;
    };

    compression = {
      enable   = lib.mkEnableOption "compressed copies of saved replays";
      autoSave = opt types.bool false;
      limitMiB = opt (types.ints.between 1 1024) 10;
    };

    audio.microphone = opt types.bool true;
    naming = {
      enable    = opt types.bool true;
      fallback  = opt (types.strMatching "[a-zA-Z0-9_-]+") "desktop";
      steam     = names;
      classes   = names;
      processes = names;
    };

    shortcuts = {
      save            = opt (types.attrsOf types.ints.positive) {};
      toggleBuffer    = opt shortcut "ALT + SHIFT + F10";
      toggleRecording = opt shortcut "ALT + F11";
    };
  };

  config.assertions = lib.mkIf cfg.enable [
    {
      assertion = osConfig.programs.gpu-screen-recorder.enable
        && config.wayland.windowManager.hyprland.enable;
      message = "Instant Replay requires GPU Screen Recorder and Hyprland.";
    }
    {
      assertion = cfg.shortcuts.save != {} && lib.all
        (n: n <= cfg.buffer.duration) (builtins.attrValues cfg.shortcuts.save);
      message = "Instant Replay needs at least one save shortcut. No duration may exceed buffer.duration.";
    }
    {
      assertion = lib.all (key: lib.count (k: k == key) keys == 1) replayKeys;
      message = "Instant Replay shortcut conflict in Hyprland.";
    }
  ];
}