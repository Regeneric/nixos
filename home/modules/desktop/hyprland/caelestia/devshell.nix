{ config, lib, pkgs, ... }:

let
  cfg = config.programs;
  bin = "${pkgs.coreutils}/bin";
in
{
  config = lib.mkIf (cfg.caelestia.enable && cfg.direnv.enable && cfg.zsh.enable) {
    programs.caelestia.extraShellPatches = [
      (pkgs.replaceVars ../../../../../patches/caelestia/devshell.patch {
        python   = "${pkgs.python3}/bin/python3";
        devshell = ./devshell.py;
      })
    ];

    programs.zsh.initContent = lib.mkAfter ''
      if [[ -n $XDG_RUNTIME_DIR && $(< /proc/$PPID/comm) == foot ]]; then
        autoload -Uz add-zsh-hook

        _hkk_devshell_clear() {
          ${bin}/rm -f -- "$XDG_RUNTIME_DIR/hkk-devshell-$PPID.json"
          unset _hkk_devshell_last
        }

        _hkk_devshell_update() {
          local file="$XDG_RUNTIME_DIR/hkk-devshell-$PPID.json"
          local target="''${PICO_PLATFORM:-${pkgs.stdenv.hostPlatform.system}}"
          local state="$HKK_DEVSHELL|$HKK_DEVSHELL_ROOT|$target"

          if [[ -z $HKK_DEVSHELL ]]; then
            [[ ! -e $file ]] || _hkk_devshell_clear
            return 0
          fi

          [[ $state != $_hkk_devshell_last || ! -e $file ]] || return 0

          ${lib.getExe pkgs.jq} -n \
            --argjson pid "$PPID" \
            --arg name "$HKK_DEVSHELL" \
            --arg project "$HKK_DEVSHELL_ROOT" \
            --arg target "$target" \
            '{pid: $pid, name: $name, project: $project, target: $target}' > "$file.tmp" &&
            ${bin}/mv -f -- "$file.tmp" "$file" &&
            _hkk_devshell_last="$state"
          return 0
        }

        add-zsh-hook precmd _hkk_devshell_update
        add-zsh-hook zshexit _hkk_devshell_clear
      fi
    '';
  };
}