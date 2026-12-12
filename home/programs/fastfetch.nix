{ lib, ... }:

let
  padl = key: lib.fixedWidthString 12 " " key;
  padr = key: key + lib.concatStrings (lib.replicate (lib.max 0 (12 - builtins.stringLength key)) " ");

  battery = {
    type     = "battery";
    key      = lib.mkDefault (padr "Battery");
    format   = lib.mkDefault "{capacity} / {#green}100%{#} - {status} ({#italic_white}{cycle-count} cycles{#})";
    temp     = lib.mkDefault true;

    percent = {
      type   = lib.mkDefault 9;    # Number and colours
      green  = lib.mkDefault 60;
      yellow = lib.mkDefault 25;
    };
  };

  bios = {
    type   = "bios";
    key    = lib.mkDefault (padr "BIOS");
    format = lib.mkDefault "{version} [{type}]";
  };

  bluetooth = {
    type = "bluetooth";
    key  = lib.mkDefault (padr "Bluetooth");
  };

  bluetoothradio = {
    type = "bluetoothradio";
    key  = lib.mkDefault (padr "Bluetooth Radio");
  };

  board = {
    type = "board";
    key  = lib.mkDefault (padr "MOBO");
  };

  bootmgr = {
    type = "bootmgr";
    key  = lib.mkDefault (padr "Boot Manager");
  };

  brightness = {
    type = "brightness";
    key  = lib.mkDefault (padr "Brightness");
  };

  btrfs = {
    type     = "btrfs";
    key      = lib.mkDefault (padr "Btrfs");

    percent = {
      type   = lib.mkDefault 9;
      green  = lib.mkDefault 60;
      yellow = lib.mkDefault 80;  
    };
  };

  camera = {
    type = "camera";
    key  = lib.mkDefault (padr "Camera");
  };

  chassis = {
    type = "chassis";    # xd
    key  = lib.mkDefault (padr "Chassis");
  };

  cpu = {
    type            = "cpu";
    key             = lib.mkDefault (padr "CPU");
    format          = lib.mkDefault "{name} {#bold_yellow}{cores-physical}c{#} / {#bold_yellow}{cores-logical}t{#} [{core-types}] @ {#bold_yellow}{freq-max}{#}";
    temp            = lib.mkDefault false;
    showPeCoreCount = lib.mkDefault true;
  };

  cpucache = {
    type = "cpucache";
    key  = lib.mkDefault (padr "CPU Cache");
  };

  cpuusage = {
    type = "cpuusage";
    key  = lib.mkDefault (padr "CPU Usage");
  };

  codec = {
    type = "codec";
    key  = lib.mkDefault (padr "Codec");
  };

  command = {
    type = "command";
    key  = lib.mkDefault (padr "Command");
  };

  colors = {
    type = "colors";
    key  = lib.mkDefault (padr "Colors");
  };

  datetime = {
    type = "datetime";
    key  = lib.mkDefault (padr "Date");
  };

  display = {
    type = "display";
    key  = lib.mkDefault (padr "Display");
  };

  disk = {
    type           = "disk";
    key            = lib.mkDefault (padr "Disk");
    format         = lib.mkDefault "{#bold_white}[{mountpoint<7}]{#} {#bold_yellow}{size-used}{#} / {#bold_yellow}{size-total}{#} ({#italic_white}{size-percentage}{#})";
    folders        = lib.mkDefault "/:/home:/nix";
    showSubvolumes = lib.mkDefault true;

    percent = {
      type         = lib.mkDefault 9;
      green        = lib.mkDefault 60;
      yellow       = lib.mkDefault 80;
    };
  };

  diskio = {
    type   = "diskio";
    key    = lib.mkDefault (padr "I/O");
    format = lib.mkDefault "{#bold_yellow}{size-read} R{#} ({#italic_white}{read-count}{#}) - {#bold_yellow}{size-written} W{#} ({#italic_white}{write-count}{#})";
  };

  de = {
    type = "de";
    key  = lib.mkDefault (padr "DE");
  };

  dns = {
    type = "dns";
    key  = lib.mkDefault (padr "DNS");
  };

  editor = {
    type = "editor";
    key  = lib.mkDefault (padr "Editor");
  };

  font = {
    type = "font";
    key  = lib.mkDefault (padr "Font");
  };

  gamepadr = {
    type = "gamepadr";
    key  = lib.mkDefault (padr "Gamepadr");
  };

  gpu = {
    type = "gpu";
    key  = lib.mkDefault (padr "GPU");
  };

  host = {
    type   = "host";
    key    = lib.mkDefault (padr "Host");
    format = lib.mkDefault "{#bold_yellow}{family}{#} ({#italic_white}{name}{#})";
  };

  icons = {
    type = "icons";
    key  = lib.mkDefault (padr "Icons");
  };

  initsystem = {
    type = "initsystem";
    key  = lib.mkDefault (padr "Init");
  };

  keyboard = {
    type = "keyboard";
    key  = lib.mkDefault (padr "Keyboard");
  };

  kernel = {
    type   = "kernel";
    key    = lib.mkDefault (padr "Kernel");
    format = lib.mkDefault "{sysname} {#bold_yellow}{release}{#} ({#italic_white}{arch}{#}) ";
  };

  lm = {
    type = "lm";
    key  = lib.mkDefault (padr "LM");
  };

  loadavg = {
    type     = "loadavg";
    key      = lib.mkDefault (padr "Load");
    compact  = lib.mkDefault true;
    
    percent = {
      type   = lib.mkDefault 9;
      green  = lib.mkDefault 60;
      yellow = lib.mkDefault 25;
    };
  };

  locale = {
    type = "locale";
    key  = lib.mkDefault (padr "Locale");
  };

  localip = {
    type = "localip";
    key  = lib.mkDefault (padr "Local IP");
  };

  media = {
    type = "media";
    key  = lib.mkDefault (padr "Media");
  };

  memory = {
    type     = "memory";
    key      = lib.mkDefault (padr "RAM");
    format   = lib.mkDefault "{#bold_yellow}{used}{#} / {#bold_yellow}{total}{#} ({percentage})"; 

    percent = {
      type   = lib.mkDefault 9;
      green  = lib.mkDefault 40;
      yellow = lib.mkDefault 80;
    };
  };

  monitor = {
    type = "monitor";
    key  = lib.mkDefault (padr "Monitor");
  };

  mouse = {
    type = "mouse";
    key  = lib.mkDefault (padr "Mouse");
  };

  netio = {
    type = "netio";
    key  = lib.mkDefault (padr "Net I/O");
  };

  openctl = {
    type = "opencl";
    key  = lib.mkDefault (padr "OpenCL");
  };

  openbgl = {
    type = "opengl";
    key  = lib.mkDefault (padr "OpenGL");
  };

  os = {
    type   = "os";
    key    = lib.mkDefault (padr "OS");
    format = lib.mkDefault "{name} {#italic_white}{version}{#}";
  };

  packages = {
    type = "packages";
    key  = lib.mkDefault (padr "Packages");
  };

  physicaldisk = {
    type = "physicaldisk";
    key  = lib.mkDefault (padr "Disk");
  };

  physicalmemory = {
    type = "physicalmemory";
    key  = lib.mkDefault (padr "Memory");
  };

  player = {
    type = "player";
    key  = lib.mkDefault (padr "Player");
  };

  poweradapter = {
    type = "poweradapter";    # xd
    key  = lib.mkDefault (padr "Power");
  };

  processes = {
    type = "processes";
    key  = lib.mkDefault (padr "Processes");
  };

  publicip = {
    type = "publicip";
    key  = lib.mkDefault (padr "Public IP");
  };

  top = {
    type = "top";
    key  = lib.mkDefault (padr "Top");
  };

  separator = {
    type = "separator";
  };

  shell = {
    type   = "shell";
    key    = lib.mkDefault (padr "Shell");
    format = lib.mkDefault "/bin/{process-name}";
  };

  sound = {
    type = "sound";
    key  = lib.mkDefault (padr "Sound");
  };

  swap = {
    type = "swap";
    key  = lib.mkDefault (padr "SWAP");
  };

  terminal = {
    type = "terminal";
    key  = lib.mkDefault (padr "Terminal");
  };

  terminalfont = {
    type = "terminalfont";
    key  = lib.mkDefault (padr "Terminal Font");
  };

  terminalsize = {
    type = "terminalsize";
    key  = lib.mkDefault (padr "Terminal Size");
  };

  terminaltheme = {
    type = "terminaltheme";
    key  = lib.mkDefault (padr "Terminal Theme");
  };

  title = {
    type = "title";
    key  = lib.mkDefault (padr "Title");
  };

  theme = {
    type = "theme";
    key  = lib.mkDefault (padr "Theme");
  };

  tpm = {
    type = "tpm";
    key  = lib.mkDefault (padr "TPM");
  };

  uptime = {
    type = "uptime";
    key  = lib.mkDefault (padr "Uptime");
  };

  users = {
    type = "users";
    key  = lib.mkDefault (padr "Users");
  };

  version = {
    type = "version";
    key  = lib.mkDefault (padr "Version");
  };

  vulkan = {
    type = "vulkan";
    key  = lib.mkDefault (padr "Vulkan");
  };

  wallpaper = {
    type = "wallpaper";
    key  = lib.mkDefault (padr "Wallpaper");
  };

  weather = {
    type = "weather";
    key  = lib.mkDefault (padr "Weather");
  };

  wm = {
    type = "wm";
    key  = lib.mkDefault (padr "WM");
  };

  wifi = {
    type = "wifi";
    key  = lib.mkDefault (padr "WiFi");
  };

  wmtheme = {
    type = "wmtheme";
    key  = lib.mkDefault (padr "WM Theme");
  };

  zpool = {
    type = "zpool";
    key  = "Zpool";
  };

  section = name: {
    type   = "custom";
    key    = lib.mkDefault " ";
    format = lib.mkDefault "─── ${name} ───────────────";
  };
in
  {
    programs.fastfetch = {

    # https://github.com/fastfetch-cli/fastfetch/wiki/Configuration
    settings = {
      general = {
        thread            = lib.mkDefault true;
        playerName        = "spotify";
        dsForceDrm        = lib.mkDefault false;
        processingTimeout = lib.mkDefault 5000;
        detectVersion     = lib.mkDefault false;
      };

      logo = {
        type                = lib.mkDefault "kitty";
        source              = lib.mkDefault "${../../assets/fastfetch/logo1.png}";
        width               = lib.mkDefault 64;
        height              = lib.mkDefault 18;
        position            = lib.mkDefault "left";

        padding = {
          top               = lib.mkDefault 1;
          bottom            = lib.mkDefault 0;
          left              = lib.mkDefault 2;
          right             = lib.mkDefault 4;
        };

        printRemaining      = lib.mkDefault true;
        preserveAspectRatio = lib.mkDefault true;    # iTerm protocol only
        cache               = lib.mkDefault true;
        animationFrame      = lib.mkDefault 1;
      };

      display = {
        common = {
          ndigits         = lib.mkDefault 1;
          spaceBeforeUnit = lib.mkDefault "always";
        };
        stat              = lib.mkDefault false;
        showErrors        = lib.mkDefault true;     # TBC
        disableLinewrap   = lib.mkDefault true;
        hideCursor        = lib.mkDefault true;
        separator         = lib.mkDefault " | ";    # TBC
        brightColor       = lib.mkDefault true;
        noBuffer          = lib.mkDefault false;
        # constants = [];
        # color = {};
        key = {
          width           = lib.mkDefault 0;
          paddingLeft     = lib.mkDefault 1;
          type            = lib.mkDefault "both-1";
          language        = lib.mkDefault "en";
        };
        size = {
          binaryPrefix    = lib.mkDefault "iec";    # 1024 B == 1 KiB
          maxPrefix       = lib.mkDefault "TB";
          ndigits         = lib.mkDefault 1;
          spaceBeforeUnit = lib.mkDefault "always";
        };
        temp = {
          unit            = lib.mkDefault "C";
          ndigits         = lib.mkDefault 1;
          spaceBeforeUnit = lib.mkDefault "always";
          # color = {};
        };
        percent = {
          type            = lib.mkDefault 3;
          ndigits         = lib.mkDefault 0;
          spaceBeforeUnit = lib.mkDefault "never";
        };
        bar = {
          width           = lib.mkDefault 5;
          # char = {};
          # border = {};
          # color = {};
        };
        freq = {
          ndigits         = lib.mkDefault 1;
          spaceBeforeUnit = lib.mkDefault "always";        
        };
        duration = {
          abbreviation    = lib.mkDefault true;
          spaceBeforeUnit = lib.mkDefault "always";
        };
        fraction = {
          ndigits         = lib.mkDefault 1;
          trailingZeros   = lib.mkDefault "always";
        };
      };

      modules = [              
        os
        
        separator

        host
        bios
        kernel
        cpu
        gpu
        memory
        battery
        shell

        separator

        disk
        loadavg
        diskio

        separator

        lm
        de
        wm

        display
        font

        separator
  
        localip
        publicip
        dns
        netio
          
        separator

        uptime
        player
        media
        datetime
      ];
    };
  };
}
