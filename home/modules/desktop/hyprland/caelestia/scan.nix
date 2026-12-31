{ config, lib, pkgs, ... }:

let
  cfg = config.programs.caelestia;

  scan = pkgs.writeShellApplication {
    name = "hkk-scan";
    runtimeInputs = [
      cfg.cli.package
      pkgs.coreutils
      pkgs.jq
      pkgs.libnotify
      pkgs.wl-clipboard
      (lib.getBin pkgs.zxing-cpp)
      (pkgs.tesseract.override { enableLanguages = [ "pol" "eng" ]; })
    ];

    text = ''
      dir=$(mktemp -d "$XDG_RUNTIME_DIR/hkk-scan.XXXXXXXX")
      trap 'rm -rf -- "$dir"' EXIT
      image="$dir/region.png"

      caelestia screenshot region --quiet --save "$image"
      [[ -s "$image" ]] || exit 0

      case "$1" in
        ocr)
          result=$(tesseract "$image" stdout -l pol+eng --psm 6)
          message="No text detected"
          ;;
        qr)
          result=$(ZXingReader -formats QRCode -mode plain -json "$image" |
            jq -rs 'if length == 1 then .[0].Text // empty else empty end')
          message="Select exactly one QR code"
          ;;
        *) exit 2 ;;
      esac

      if [[ "$result" =~ [^[:space:]] ]]; then
        printf '%s' "$result" | wl-copy --type 'text/plain;charset=utf-8'
      else
        notify-send -a "Screen scan" "Screen scan" "$message"
      fi
    '';
  };

  shortcuts = {
    "SUPER + Print" = {
      mode  = "ocr";
      label = "Copy text from screen (OCR)";
    };
    "SUPER + SHIFT + Print" = {
      mode  = "qr";
      label = "Copy QR code contents";
    };
  };
in
{
  options.programs.caelestia.scan.enable =
    lib.mkEnableOption "Screen OCR and QR scanning" // { default = true; };

  config = lib.mkIf (cfg.enable && cfg.cli.enable && cfg.scan.enable) {
    hkk.hyprland.shortcutLabels = lib.mapAttrs (_: item: {
      group = "Screenshots";
      inherit (item) label;
    }) shortcuts;

    wayland.windowManager.hyprland.settings.bind = lib.mapAttrsToList (key: item: {
      _args = [
        key
        (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("${lib.getExe scan} ${item.mode}")'')
      ];
    }) shortcuts;
  };
}