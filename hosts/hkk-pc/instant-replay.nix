{ lib, ... }:

{
  programs.gpu-screen-recorder.enable = true;

  users.groups.replay.members = [ "hkk" ];
  security.wrappers.gsr-kms-server = {
    group       = lib.mkForce "replay";
    permissions = "u+rx,g+rx,o-rwx";
  };

  home-manager.users.hkk = {
    imports = [ ../../home/modules/desktop/hyprland/instant-replay ];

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

      audio.microphone = true;

      # Name recording based on active process
      # naming = {
      #   steam = {
      #     "107410" = "arma3";
      #     "730"    = "counterstrike2";
      #   };
      #   classes = {
      #     "cs2" = "counterstrike2";
      #   };
      #   processes = {
      #     "arma3_x64.exe" = "arma3";
      #     "cs2"           = "counterstrike2";
      #   };
      # };

      shortcuts = {
        save = {
          "ALT + F8"  = 30; "MOD5 + F8"  = 30;    # Save last 30 seconds - Alt and AltGr
          "ALT + F9"  = 60; "MOD5 + F9"  = 60;    # Save last 60 seconds - Alt and AltGr
          "ALT + F10" = 90; "MOD5 + F10" = 90;    # Save last 90 seconds - Alt and AltGr
        };
        toggleBuffer    = "ALT + SHIFT + F10";
        toggleRecording = "ALT + F11";
      };
    };
  };
}