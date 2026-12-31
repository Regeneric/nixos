{
  imports = [ ../../../modules/desktop/hyprland/instant-replay ];

  hkk.desktop.instantReplay = {
    enable     = true;
    autoStart  = true;
    stopOnLock = true;
    monitor    = "DP-1";
    directory  = "/storage/recordings";

    buffer = {
      duration = 90;       # Max recording duration in seconds
      storage  = "ram";    # Be careful if you want to use 'disk'
    };

    video = {
      codec   = "av1";
      fps     = 60;
      bitrate = 30000;
      format  = "mkv";
    };

    compression = {
      enable   = true;
      autoSave = true;
      limitMiB = 10;
    };

    audio.microphone = true;

    # Name recording based on active process
    # naming = {
    #   steam = {
    #     "107410" = "arma3";
    #     "730"    = "counterstrike2";
    #   };
    #   classes = {
    #     "cs2" = "counterstrike2";
    #     "arma3_x64.exe" = "arma3";
    #   };
    #   processes = {
    #     "arma3_x64.exe" = "arma3";
    #     "cs2"           = "counterstrike2";
    #   };
    # };

    shortcuts = {
      save = {
        "ALT + F8"  = 30; "MOD5 + F8"  = 30;
        "ALT + F9"  = 60; "MOD5 + F9"  = 60;
        "ALT + F10" = 90; "MOD5 + F10" = 90;
      };
      toggleBuffer    = "ALT + SHIFT + F10";
      toggleRecording = "ALT + F11";
    };
  };
}