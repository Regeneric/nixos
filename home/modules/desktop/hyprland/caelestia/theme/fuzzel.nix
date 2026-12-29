{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = cfg.enable && config.hkk.caelestia.templates.fuzzel
            && !config.hkk.caelestia.theme.targets.fuzzel;
  font    = builtins.head config.fonts.fontconfig.defaultFonts.monospace;
  state   = "${config.xdg.stateHome}/caelestia";

  colours = {
    background      = "surface";
    text            = "onSurface";
    input           = "onSurface";
    prompt          = "primary";
    placeholder     = "outline";
    match           = "primary";
    selection       = "surfaceContainerHighest";
    selection-text  = "onSurface";
    selection-match = "secondary";
    counter         = "onSurfaceVariant";
    border          = "primary";
  };

  applyTheme = pkgs.writeShellScript "caelestia-fuzzel" ''
    set -euo pipefail
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.jq ]}

    dir="${state}"
    mkdir -p "$dir"
    tmp=$(mktemp "$dir/fuzzel.ini.XXXXXXXX")
    trap 'rm -f "$tmp"' EXIT

    if [[ -n "''${SCHEME_COLOURS:-}" ]]; then
      printf '%s' "$SCHEME_COLOURS"
    else
      jq -e '.colours' "$dir/scheme.json"
    fi | jq -er --argjson roles '${builtins.toJSON colours}' '
      . as $palette | "[colors]", (
        $roles | to_entries[] |
        $palette[.value] as $hex |
        if ($hex | test("^[0-9a-fA-F]{6}$"))
        then .key + "=" + $hex + (if .key == "background" then "ee" else "ff" end)
        else error("Invalid colour: \(.value)")
        end
      )
    ' > "$tmp"

    mv -fT "$tmp" "$dir/fuzzel.ini"
  '';
in
{
  options.hkk.caelestia.templates.fuzzel =
    lib.mkEnableOption "Caelestia theming for Fuzzel";

  config = {
    hkk.caelestia.templates.fuzzel = lib.mkDefault true;
    hkk.caelestia.theme.postHook = lib.mkIf enabled "${applyTheme}";

    programs.fuzzel = lib.mkIf enabled {
      enable  = true;
      package = null;

      settings = {
        main = {
          include        = "${state}/fuzzel.ini";
          font           = lib.mkDefault "${font}:size=10";
          dpi-aware      = false;
          layer          = "overlay";
          width          = 64;
          lines          = 12;
          horizontal-pad = 16;
          vertical-pad   = 12;
          inner-pad      = 8;
          match-counter  = true;
        };

        border = {
          width  = 1;
          radius = 16;
        };
      };
    };

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable) [ "-${applyTheme}" ];
  };
}