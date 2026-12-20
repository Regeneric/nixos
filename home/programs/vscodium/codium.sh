data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/hkk/vscodium/nixos"
settings="${XDG_CONFIG_HOME:-$HOME/.config}/VSCodium/User/settings.json"

root="${HKK_CODIUM_ROOT:-}"
if [[ ${HKK_CODIUM_TRUST:-} == 1 && $root == /* && -f "$root/.envrc" &&
      $# == 1 && $1 != -* && -d "$1" && "$1" -ef "$root" ]] &&
   approved=$(direnv exec "$root" printenv HKK_CODIUM_TRUST) &&
   [[ $approved == 1 ]]; then
  project_id=$(printf '%s' "$root" | sha256sum)
  data_dir="${data_dir}-trusted-${project_id%% *}"
  set -- --disable-workspace-trust --new-window "$root"
fi

mkdir -p "$data_dir/User"
if [[ -f "$settings" && ! -e "$data_dir/User/settings.json" && ! -L "$data_dir/User/settings.json" ]]; then
  ln -s "$settings" "$data_dir/User/settings.json"
fi

unset VSCODE_IPC_HOOK_CLI
exec "$CODIUM_BIN" --user-data-dir "$data_dir" "$@"
