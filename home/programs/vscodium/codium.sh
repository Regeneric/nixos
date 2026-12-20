profile_dir="${XDG_DATA_HOME:-$HOME/.local/share}/hkk/vscodium/$CODIUM_PROFILE"
data_dir="$profile_dir"
settings="$profile_dir/settings.json"
previous="$profile_dir/.declared.json"
global="${XDG_CONFIG_HOME:-$HOME/.config}/VSCodium/User/settings.json"

root="${HKK_CODIUM_ROOT:-}"
if [[ ${HKK_CODIUM_TRUST:-} == 1 && $root == /* && -f "$root/.envrc" &&
      $# == 1 && $1 != -* && -d "$1" && "$1" -ef "$root" ]] &&
   approved=$(direnv exec "$root" printenv HKK_CODIUM_TRUST) &&
   [[ $approved == 1 ]]; then
  project_id=$(printf '%s' "$root" | sha256sum)
  data_dir="$profile_dir/trusted/${project_id%% *}"
  set -- --disable-workspace-trust --new-window "$root"
fi

mkdir -p "$data_dir/User"
link="$data_dir/User/settings.json"

# Only replace links created by the previous launcher.
if [[ -L "$link" ]]; then
  target=$(readlink "$link")
  if [[ $target != "$global" && $target != "$settings" ]]; then
    echo "Unexpected settings link: $link -> $target" >&2
    exit 1
  fi
elif [[ -e "$link" ]]; then
  echo "Existing settings file: $link" >&2
  exit 1
fi

# Sync on changes to the Nix configuration only.
if [[ ! -f "$settings" ]] || ! cmp -s "$previous" "$CODIUM_SETTINGS"; then
  tmp=$(mktemp "$profile_dir/.settings.XXXXXXXX")
  trap 'rm -f -- "$tmp"' EXIT

  if [[ -s "$settings" ]]; then
    old="$previous"
    [[ -f "$old" ]] || old=/dev/null
    pyjson5 --as-json "$settings" |
      jq -e --slurpfile old "$old" --slurpfile new "$CODIUM_SETTINGS" '
        if type != "object" then error("Expected a settings object") else
          delpaths([($old[0] // {} | keys[]) | [.]]) + $new[0]
        end
      ' > "$tmp"
    cp -p "$settings" "$settings.bak"
  else
    cp "$CODIUM_SETTINGS" "$tmp"
  fi

  mv -fT "$tmp" "$settings"
  trap - EXIT
  install -m 600 "$CODIUM_SETTINGS" "$previous"
fi

if [[ ! -L "$link" || $target != "$settings" ]]; then
  ln -sfnT "$settings" "$link"
fi

tasks="$data_dir/User/tasks.json"
if [[ -n $CODIUM_TASKS ]]; then
  if [[ ! -e "$tasks" && ! -L "$tasks" ]] ||
     [[ -L "$tasks" && $(readlink "$tasks") == /nix/store/*-codium-"$CODIUM_PROFILE"-tasks.json ]]; then
    ln -sfnT "$CODIUM_TASKS" "$tasks"
  else
    echo "Keeping existing user tasks: $tasks" >&2
  fi
fi

unset VSCODE_IPC_HOOK_CLI
if [[ $HOSTNAME == hkk-pc && ${XDG_SESSION_TYPE:-} == wayland ]]; then
  set -- --disable-features=WaylandFractionalScaleV1 "$@"
fi
exec "$CODIUM_BIN" --user-data-dir "$data_dir" "$@"
