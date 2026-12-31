{ config, lib, pkgs, ... }:

let
  cfg = config.hkk.desktop.instantReplay;

  compressor = pkgs.writeShellScript "compress-replay" ''
    export PATH=${lib.makeBinPath [ pkgs.ffmpeg-headless pkgs.libnotify ]}
    exec ${pkgs.python3}/bin/python3 -IB ${./compress.py} "$@"
  '';

  tool = pkgs.writeShellScriptBin "hkk-replay" ''
    export PATH="/run/current-system/sw/bin:/run/wrappers/bin:${lib.makeBinPath [ pkgs.pulseaudio pkgs.libnotify ]}:$PATH"
    ${lib.optionalString cfg.compression.enable ''
      export HKK_REPLAY_COMPRESS=${compressor}
    ''}
    exec ${pkgs.python3}/bin/python3 -B ${./replay.py} "$@"
  '';

  cmd     = "${tool}/bin/hkk-replay";
  session = "hyprland-session.target";

  bind = key: args: {
    _args = [
      key
      (lib.generators.mkLuaInline ''hl.dsp.exec_cmd([[${cmd} ${args}]])'')
    ];
  };

  settings = (pkgs.formats.json {}).generate "instant-replay.json" cfg;
in
{
  imports = [ ./options.nix ];

  config = lib.mkIf cfg.enable {
    home.packages = [ tool ];
    xdg.configFile."hkk/instant-replay.json".source = settings;

    systemd.user.services.hkk-replay = {
      Unit = {
        Description = "Instant Replay for Hyprland";
        X-Restart-Triggers = [ "${settings}" ];
        PartOf      = [ session ];
        After       = [ session ];
      };
      Service = {
        ExecStart            = "${cmd} daemon";
        KillMode             = "mixed";
        TimeoutStopSec       = 25;
        Restart              = "on-failure";
        RestartSec           = 3;
        RuntimeDirectory     = "hkk-replay";
        RuntimeDirectoryMode = "0700";
        UMask                = "0077";
      };
      Install.WantedBy = [ session ];
    };

    wayland.windowManager.hyprland.settings.bind = with cfg.shortcuts; [
      (bind toggleBuffer "toggle")
      (bind toggleRecording "record")
    ] ++ lib.mapAttrsToList (key: n: bind key "save ${toString n}") save;
  };
}