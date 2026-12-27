{ config, lib, pkgs, caelestiaShell, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = cfg.enable && config.programs.vesktop.enable && config.hkk.caelestia.templates.vesktop;

  midnight = import ./midnight.nix { inherit pkgs caelestiaShell; };
  theme    = "caelestia.theme.css";

  applyTheme = pkgs.writeShellScript "caelestia-vesktop" ''
    set -euo pipefail
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.jq pkgs.dart-sass ]}

    dir="${config.xdg.configHome}/vesktop/themes"
    mkdir -p "$dir"
    tmp=$(mktemp -d "$dir/.caelestia.XXXXXXXX")
    trap 'rm -rf "$tmp"' EXIT

    if [[ -n "''${SCHEME_COLOURS:-}" ]]; then
      printf '%s' "$SCHEME_COLOURS"
    else
      jq '.colours' "${config.xdg.stateHome}/caelestia/scheme.json"
    fi | jq -r 'to_entries[] | "$\(.key): #\(.value);"' > "$tmp/_colours.scss"

    cat ${midnight}/midnight.css > "$tmp/theme.css"
    sass -I "$tmp" ${midnight}/discord.scss >> "$tmp/theme.css"
    mv -fT "$tmp/theme.css" "$dir/${theme}"
  '';
in
{
  options.hkk.caelestia = {
    templates.vesktop = lib.mkEnableOption "Caelestia colours for Vesktop";

    theme.postHook = lib.mkOption {
      type    = lib.types.lines;
      default = "";
    };
  };

  config = {
    hkk.caelestia.templates.vesktop = lib.mkDefault true;
    hkk.caelestia.theme.postHook    = lib.mkIf enabled "${applyTheme}";

    home.packages = lib.mkIf enabled [ pkgs.figtree ];

    programs.vesktop.vencord.settings.enabledThemes =
      lib.mkIf config.programs.vesktop.enable (lib.mkDefault (lib.optional enabled theme));

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable) [ "-${applyTheme}" ];
  };
}