{ config, lib, pkgs, ... }:

let
  cfg     = config.programs.caelestia;
  enabled = config.hkk.caelestia.theme.targets.terminal;
  cli     = lib.getExe cfg.cli.package;

  sequences = "${config.xdg.stateHome}/caelestia/sequences.txt";

  init = ''
    if [[ -t 1 && "$TERM" != linux && "$TERM" != dumb && -r "${sequences}" ]]; then
      ${pkgs.coreutils}/bin/cat "${sequences}"
    fi
  '';

  applyTerminal = pkgs.writeShellScript "caelestia-terminal" ''
    set -e

    if [[ ! -s "${sequences}" ]] || ${pkgs.gnugrep}/bin/grep -aFq $'\033]17;' "${sequences}"; then
      name=$(${cli} scheme get --name)
      exec ${cli} scheme set --name "$name"
    fi
  '';
in
{
  config = lib.mkIf cfg.enable {
    hkk.caelestia.theme.targets.terminal = lib.mkDefault true;

    programs = lib.mkIf enabled {
      zsh.initContent = lib.mkBefore init;
      bash.initExtra  = lib.mkBefore init;

      zsh.syntaxHighlighting.styles = {
        unknown-token        = lib.mkDefault "fg=203,bold";    # Red
        single-hyphen-option = lib.mkDefault "fg=220";         # Yellow
        double-hyphen-option = lib.mkDefault "fg=220";         # Yellow
      };

      nushell.extraConfig = lib.mkBefore ''
        if (is-terminal --stdout) and ($env.TERM? not-in [linux dumb]) and ("${sequences}" | path exists) {
          print -n (open --raw "${sequences}")
        }
      '';
    };

    systemd.user.services.caelestia.Service.ExecStartPre =
      lib.mkIf (enabled && cfg.systemd.enable && cfg.cli.enable) [ "-${applyTerminal}" ];
  };
}