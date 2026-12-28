{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = cfg.enable && config.hkk.caelestia.templates.hyprtoolkit;
  fonts   = config.fonts.fontconfig.defaultFonts;
  state   = "${config.xdg.stateHome}/caelestia";
  palette = "${state}/hyprtoolkit.conf";

  colours = {
    background       = "surfaceContainerLow";
    base             = "surfaceContainerHigh";
    alternate_base   = "surfaceContainerHighest";
    text             = "onSurface";
    bright_text      = "onSurface";
    link_text        = "secondary";
    accent           = "primary";
    accent_secondary = "secondary";
  };

  applyTheme = pkgs.writeShellScript "caelestia-hyprtoolkit" ''
    set -euo pipefail
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.jq ]}

    mkdir -p "${state}"
    tmp=$(mktemp "${palette}.XXXXXXXX")
    trap 'rm -f "$tmp"' EXIT

    if [[ -n "''${SCHEME_COLOURS:-}" ]]; then
      printf '%s' "$SCHEME_COLOURS"
    else
      jq -e '.colours' "${state}/scheme.json"
    fi | jq -er --argjson roles '${builtins.toJSON colours}' '
      . as $palette | $roles | to_entries[] |
      $palette[.value] as $hex |
      if ($hex | test("^[0-9a-fA-F]{6}$"))
      then "\(.key) = 0xFF\($hex)"
      else error("Invalid colour: \(.value)")
      end
    ' > "$tmp"

    mv -fT "$tmp" "${palette}"
  '';
in
{
  options.hkk.caelestia.templates.hyprtoolkit =
    lib.mkEnableOption "Caelestia theming for Hyprtoolkit";

  config = {
    hkk.caelestia.templates.hyprtoolkit = lib.mkDefault true;
    hkk.caelestia.theme.postHook = lib.mkIf enabled "${applyTheme}";

    programs.hyprtoolkit = lib.mkIf enabled {
      enable  = true;
      package = null;

      settings = {
        source                = palette;
        font_family           = builtins.head fonts.sansSerif;
        font_family_monospace = builtins.head fonts.monospace;
        icon_theme            = config.hkk.caelestia.theme.iconTheme;
        rounding_large        = 16;
        rounding_small        = 10;
      };
    };

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable) [ "-${applyTheme}" ];
  };
}