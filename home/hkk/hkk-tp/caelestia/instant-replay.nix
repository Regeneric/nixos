{
  imports = [ ../../../modules/desktop/hyprland/instant-replay ];

  hkk.desktop.instantReplay = {
    enable     = true;
    autoStart  = false;    # On hkk-tp I don't want to autostart it
    stopOnLock = true;
    monitor    = "eDP-1";
    directory  = "/home/hkk/recordings";

    buffer = {
      duration = 30;       # Max recording duration in seconds
      storage  = "ram";    # Be careful if you want to use 'disk'
    };

    video = {
      codec   = "av1";
      fps     = 30;
      bitrate = 12000;
      format  = "mkv";
    };

    audio.microphone = true;

    compression = {
      enable   = true;
      autoSave = true;
      limitMiB = 10;
    };

    shortcuts = {
      save = {
        "ALT + F8"  = 30; "MOD5 + F8"  = 30;
        # "ALT + F9"  = 60; "MOD5 + F9"  = 60;
        # "ALT + F10" = 90; "MOD5 + F10" = 90;
      };
      toggleBuffer    = "ALT + SHIFT + F10";
      toggleRecording = "ALT + F11";
    };
  };
}