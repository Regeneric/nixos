{ config, lib, osConfig, pkgs, ... }:

let
  padl = key: lib.fixedWidthString 12 " " key;
  padr = key: key + lib.concatStrings (lib.replicate (lib.max 0 (12 - builtins.stringLength key)) " ");

  isFoot       = osConfig.hkk.desktop.terminal == "foot";
  showPublicIP = true;

  section = name:
    let
      rule = lib.concatStrings (lib.replicate (59 - builtins.stringLength name) "─");
    in {
      type   = "custom";
      key    = " ";
      format = "{##ff525d}━━  {#}{##ffb4aa}{#1}${name}{#}  {##724744}${rule}{#}";
    };

  bar = {
    width  = 12;
    char   = { elapsed = "━"; total = "━"; };
    border = { left = ""; right = ""; };
    color  = { elapsed = "38;2;255;82;93"; total = "38;2;89;59;56"; };
  };

  percentBar = ''
    def color($code):
      if ($ENV.NO_COLOR // "") == "" then "\u001b[\($code)m" else "" end;
    def signal($pct):
      ($pct * $bar.width / 100 | round) as $n |
      color($bar.color.elapsed) + ($bar.char.elapsed * $n) +
      color($bar.color.total) + ($bar.char.total * ($bar.width - $n)) +
      color("0") + "  \($pct | round)%";
  '';

  usage = used: total: percentage:
    "{${used}>9} {##bd827c}/{#} {${total}>9}      {${percentage}-bar}  {${percentage}}";

  traffic = rx: tx:
    "{##ffb4aa}↓{#} {${rx}<12}  {##ffb4aa}↑{#} {${tx}}";

  generation = {
    type      = "command";
    key       = "Generation";
    keyIcon   = "";
    useOutput = "stdout";
    text = ''
      profile=/nix/var/nix/profiles/system
      gen=$(readlink "$profile" | sed -n 's|^.*system-\([0-9][0-9]*\)-link$|\1|p')
      test -n "$gen" || exit 1
      printf '%s' "$gen"
      if ! test "$profile" -ef /run/current-system; then
        printf '  (profile differs from running system)'
      fi
      if test -e /run/booted-system/kernel && test -e /run/current-system/kernel &&
         ! test /run/booted-system/kernel -ef /run/current-system/kernel; then
        printf '  \033[33mKernel changed - reboot pending\033[0m'
      fi
    '';
  };

  configured = builtins.attrNames osConfig.containers;
  autoStart  = builtins.filter (name: osConfig.containers.${name}.autoStart) configured;
  unitNames  = map (name: "container@${name}.service") configured;

  containerStatus = {
    type      = "command";
    key       = "Containers";
    keyIcon   = "";
    useOutput = "stdout";
    text = ''
      running=$(systemctl --system --no-pager --plain --no-legend list-units \
        --state=running ${lib.escapeShellArgs unitNames}) || exit 1
      printf '%s\n' "$running" | awk -v total=${toString (builtins.length configured)} \
        -v expected=${lib.escapeShellArg (lib.concatStringsSep " " autoStart)} '
        $1 ~ /^container@/ { active[$1] = 1 }
        END {
          printf "%d running / %d configured", length(active), total
          n = split(expected, names, " ")
          for (i = 1; i <= n; i++)
            if (!active["container@" names[i] ".service"])
              printf "  \033[33m%s stopped\033[0m", names[i]
        }'
    '';
  };

  interface = localip // {
    key    = "Interface";
    format = "{ifname}";
  };

  adaptiveLogo = ''
    fastfetch() {
      if (( $# )) || [[ ! -t 1 ]] || (( COLUMNS >= 145 )); then
        command fastfetch "$@"
      elif (( COLUMNS >= 109 )); then
        command fastfetch --logo-width 34 --logo-height ${if isFoot then "0" else "10"}
      else
        command fastfetch --logo-type none
      fi
    }
  '';

  battery = {
    type   = "battery";
    key    = lib.mkDefault "Battery";
    format = lib.mkDefault "{status<24}   {capacity-bar}  {capacity}";
  };

  bios = {
    type   = "bios";
    key    = lib.mkDefault "BIOS";
    format = lib.mkDefault "{version}{?type}  {type}{?}";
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
    type   = "cpu";
    key    = lib.mkDefault "CPU";
    format = lib.mkDefault "{name}{?cores-physical}   {cores-physical}C / {cores-logical}T{?}{?freq-max}   {freq-max}{?}{?temperature}   {temperature}{?}";
    temp   = { green = 60; yellow = 80; };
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
    key  = lib.mkDefault "Date";
  };

  display = {
    type   = "display";
    key    = lib.mkDefault "Display";
    format = lib.mkDefault "{name<15} {width}×{height}{?refresh-rate}  {refresh-rate>3} Hz{?}{?inch}    {inch}″{?}";
  };

  disk = {
    type           = "disk";
    key            = lib.mkDefault "{mountpoint}";
    format         = lib.mkDefault (usage "size-used" "size-total" "size-percentage");
    showSubvolumes = lib.mkDefault false;
  };

  diskio = {
    type   = "diskio";
    key    = lib.mkDefault "{dev-path}";
    format = lib.mkDefault (traffic "size-read" "size-written");
  };

  de = {
    type = "de";
    key  = lib.mkDefault "Desktop";
  };

  dns = {
    type = "dns";
    key  = lib.mkDefault "DNS";
  };

  editor = {
    type = "editor";
    key  = lib.mkDefault (padr "Editor");
  };

  font = {
    type = "font";
    key  = lib.mkDefault "Font";
  };

  gamepadr = {
    type = "gamepad";
    key  = lib.mkDefault (padr "Gamepad");
  };

  gpu = {
    type   = "gpu";
    key    = lib.mkDefault "GPU";
    format = lib.mkDefault "{name}{?driver}   {driver<16}{?}{?temperature}   {temperature}{?}";
    temp   = { green = 60; yellow = 80; };
  };

  host = {
    type   = "host";
    key    = lib.mkDefault "Host";
    format = lib.mkDefault "{?family}{family}  {?}{name}";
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
    key    = lib.mkDefault "Kernel";
    format = lib.mkDefault "{sysname} {release}  {arch}";
  };

  lm = {
    type = "lm";
    key  = lib.mkDefault "Login";
  };

  loadavg = {
    type    = "loadavg";
    key     = lib.mkDefault "Load";
    compact = lib.mkDefault true;
  };

  locale = {
    type = "locale";
    key  = lib.mkDefault (padr "Locale");
  };

  localip = {
    type = "localip";
    key  = lib.mkDefault "Local IP";
    defaultRouteOnly = true;
  };

  media = {
    type = "media";
    key  = lib.mkDefault "Media";
  };

  memory = {
    type   = "memory";
    key    = lib.mkDefault "Memory";
    format = lib.mkDefault (usage "used" "total" "percentage");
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
    type   = "netio";
    key    = lib.mkDefault "Traffic";
    format = lib.mkDefault (traffic "rx-size" "tx-size");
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
    key    = lib.mkDefault "OS";
    format = lib.mkDefault "{name} {version}";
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
    key  = lib.mkDefault "Player";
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
    key  = lib.mkDefault "Public IP";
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
    key    = lib.mkDefault "Shell";
    format = lib.mkDefault "{process-name}";
  };

  sound = {
    type      = "sound";
    key       = lib.mkDefault "Audio";
    soundType = "main";
    format    = lib.mkDefault "{name<24}   {volume-percentage-bar}  {volume-percentage}";
  };

  headphoneBattery = {
    type      = "command";
    key       = "Battery";
    keyIcon   = "";
    useOutput = "stdout";
    text = ''
      levels=/run/hkk-peripherals/levels.json
      test -r "$levels" || exit 1
      ${lib.getExe pkgs.jq} -er --argjson bar ${lib.escapeShellArg (builtins.toJSON bar)} '
        ${percentBar}
        .headphones.level |
        select(type == "number" and . >= 0 and . <= 100) |
        ("Cloud Alpha - Headphones" + (" " * 27))[:27] + signal(.)
      ' "$levels" 2>/dev/null
    '';
  };

  swap = {
    type   = "swap";
    key    = lib.mkDefault "Swap";
    format = lib.mkDefault (usage "used" "total" "percentage");
  };

  terminal = {
    type = "terminal";
    key  = lib.mkDefault "Terminal";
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
    type   = "title";
    format = lib.mkDefault "{##ff525d}   {#}{#1}{user-name}{##ff525d}@{#}{#1}{host-name}{#}";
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
    key  = lib.mkDefault "Uptime";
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
    key  = lib.mkDefault "Compositor";
  };

  wifi = {
    type      = "command";
    key       = "Wi-Fi";
    keyIcon   = "";
    useOutput = "stdout";
    text = ''
      fastfetch --config none --structure localip:wifi --format json |
        ${lib.getExe pkgs.jq} -r --argjson bar ${lib.escapeShellArg (builtins.toJSON bar)} '
          ${percentBar}

          [.[0].result[]? | select(.defaultRoute.ipv4 or .defaultRoute.ipv6) | .name] as $routes |
          .[1].result[]? | .inf.description as $dev |
          select(.conn.status == "connected" and ($routes | index($dev))) |
          .conn | (.protocol // "Wi-Fi" | sub("^.*\\((?<std>Wi-Fi [^)]+)\\)$"; "\(.std)")) as $label |
          if .signalQuality == null then $label
          else ($label + (" " * 27))[:27] + signal(.signalQuality)
          end
        '
    '';
  };

  wmtheme = {
    type = "wmtheme";
    key  = lib.mkDefault (padr "WM Theme");
  };

  zpool = {
    type = "zpool";
    key  = "Zpool";
  };

  caelestia = {
    type      = "command";
    key       = de.key;
    keyIcon   = "";
    useOutput = "stdout";
    text = ''
      test -n "$HYPRLAND_INSTANCE_SIGNATURE" &&
        systemctl --user is-active --quiet caelestia.service &&
        printf '%s\n' 'Caelestia (Quickshell)'
    '';
  };

  hyprDisplays = {
    type       = "command";
    key        = display.key;
    keyIcon    = "󰍹";
    useOutput  = "stdout";
    splitLines = true;
    text = ''
      test -n "$HYPRLAND_INSTANCE_SIGNATURE" || exit 1
      ${osConfig.programs.hyprland.package}/bin/hyprctl monitors -j | ${lib.getExe pkgs.jq} -r '
        sort_by(.model)[] | select(.disabled != true) |
        (if (.model | length) > 0 then .model else .name end) as $model |
        (if .make == "Acer Technologies" and ($model | startswith("Acer ") | not)
         then "Acer " + $model else $model end) as $label |
        (.physicalWidth // 0) as $w | (.physicalHeight // 0) as $h |
        (($label | gsub("[[:cntrl:]]"; "")) + "               ")[:15] +
        " \(.width)×\(.height)" +
        (if .refreshRate > 0 then
           (.refreshRate | round | tostring) as $hz |
           "  " + (if ($hz | length) < 3 then ("  " + $hz)[-3:] else $hz end) + " Hz"
         else "" end) +
        (if $w > 0 and $h > 0 then "    \((($w*$w + $h*$h | sqrt) / 25.4) | round)″" else "" end)
      '
    '';
  };

  fallback = module: module // { condition.succeeded = false; };

  session = if osConfig.hkk.desktop.environment == "hyprland"
    then [ wm caelestia (fallback de) hyprDisplays (fallback display) ]
    else [ de wm display ];

in
{
  programs.zsh.initContent = lib.mkIf config.programs.fastfetch.enable adaptiveLogo;
  programs.bash.initExtra  = lib.mkIf config.programs.fastfetch.enable adaptiveLogo;

  programs.fastfetch.settings = {
    general = {
      thread            = true;
      playerName        = "spotify";
      processingTimeout = 5000;
      detectVersion     = false;
    };

    logo = {
      type     = lib.mkDefault (if isFoot then "sixel" else "kitty");
      source   = lib.mkDefault "${../../assets/fastfetch/logo1.png}";
      width    = lib.mkDefault 70;
      position = "left";
      padding = {
        top   = lib.mkDefault 1;
        left  = lib.mkDefault 2;
        right = lib.mkDefault 6;
      };
      printRemaining = false;
    } // lib.optionalAttrs (!isFoot) {
      height = lib.mkDefault 20;
    };

    display = {
      showErrors      = false;
      disableLinewrap = true;
      separator       = "  ";
      key             = { type = "both-1"; width = 17; };
      color           = { keys = "#ffb4aa"; output = "#f4e3df"; };
      common.ndigits  = 1;
      size.ndigits    = 1;
      freq            = { ndigits = 1; spaceBeforeUnit = "always"; };
      duration.abbreviation = true;
      percent = { type = 3; ndigits = 0; };
      inherit bar;
    };

    modules = lib.mkDefault ([
      title

      (section "SYSTEM")
      os
      kernel
      generation
      uptime
      loadavg
    ] ++ lib.optional (configured != []) containerStatus ++ [

      (section "HARDWARE")
      host
      bios
      cpu
      gpu
      memory
      swap
      battery

      (section "STORAGE")
      disk
      diskio

      (section "SESSION")
      lm
    ] ++ session ++ [
      font
      shell
      terminal
      sound
    ] ++ lib.optional (osConfig.services.hkk-peripherals.enable or false) headphoneBattery ++ [
      player
      media
      datetime

      (section "NETWORK")
      interface
      wifi
      localip
    ] ++ lib.optional showPublicIP publicip ++ [
      dns
      netio
    ]);
  };
}
