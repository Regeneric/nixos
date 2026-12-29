set -euo pipefail

fail() { printf 'hkk-update: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'HELP'
hkk-update [HOST | --all] [--tools] [--input NAME ...]
hkk-update --init HOST
hkk-update --promote SOURCE (HOST ... | --all)

Without a target, update the current host. --tools selects the root lock.
Run from the configuration repository. No system is activated.
HELP
}

check_host() {
  [[ $1 =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || fail "Invalid host: $1"
  [[ $1 != hkk-rescue ]] || fail 'hkk-rescue shares the hkk-pc lock. Select hkk-pc.'
  [[ -f hosts/$1/default.nix && ! -L hosts/$1 ]] || fail "Unknown host: $1"
}

check_lock() {
  [[ -f $1 && ! -L $1 && -s $1 ]] || fail "Missing or unsafe lock: $1"
  jq -e '.nodes[.root].inputs | type == "object"' "$1" >/dev/null || fail "Invalid lock: $1"
}

mode=update
source_host=
all=false
tools=false
hosts=()
inputs=()
while (( $# )); do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --init|--promote)
      [[ $mode == update && $# -ge 2 ]] || fail "Expected one host after $1"
      mode=${1#--}
      source_host=$2
      shift ;;
    --all) all=true ;;
    --tools) tools=true ;;
    --input)
      [[ $# -ge 2 && $2 =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || fail 'Expected an input name'
      inputs+=("$2")
      shift ;;
    -*) fail "Unknown option: $1" ;;
    *) hosts+=("$1") ;;
  esac
  shift
done

if [[ ! -f flake.nix || ! -d hosts ]]; then
  root=$(git rev-parse --show-toplevel) || fail 'Run from the configuration repository.'
  cd "$root"
fi
[[ -f flake.nix && -d hosts && ! -L hosts ]] || fail 'Missing flake.nix or hosts directory.'
exec 9< .
flock -n 9 || fail 'Another update is in progress.'

if [[ $mode != update ]]; then
  [[ $tools == false && ${#inputs[@]} == 0 ]] || fail 'Only updates accept --tools or --input.'
  check_host "$source_host"
fi

if [[ $mode == init ]]; then
  [[ $all == false && ${#hosts[@]} == 0 ]] || fail 'Usage: hkk-update --init HOST'
  check_lock flake.lock
  target="hosts/$source_host/flake.lock"
  [[ ! -e $target && ! -L $target ]] || fail "Already exists: $target"
  # Publish a separate copy without replacing an existing file.
  tmp=$(mktemp "hosts/$source_host/.init.XXXXXXXX")
  trap 'rm -f -- "$tmp"' EXIT
  install -m 0644 flake.lock "$tmp"
  ln -T -- "$tmp" "$target"
  printf 'Created %s from flake.lock\n' "$target"
  exit 0
fi

if [[ $all == true ]]; then
  (( ${#hosts[@]} == 0 )) || fail 'Choose --all or explicit hosts.'
  for file in hosts/*/default.nix; do
    host=${file#hosts/}
    host=${host%/default.nix}
    [[ $host != hkk-rescue && $host != "$source_host" ]] && hosts+=("$host")
  done
  (( ${#hosts[@]} )) || fail 'No target hosts.'
elif [[ $mode == promote ]]; then
  (( ${#hosts[@]} )) || fail 'Select a destination or --all.'
elif [[ $tools == false && ${#hosts[@]} == 0 ]]; then
  hosts+=("$(uname -n)")
fi

targets=()
if [[ $tools == true ]]; then targets+=(flake.lock); fi
if [[ $mode == promote ]]; then
  source_lock="hosts/$source_host/flake.lock"
  check_lock "$source_lock"
fi
declare -A seen=()
for host in "${hosts[@]}"; do
  check_host "$host"
  [[ -z ${seen[$host]:-} ]] || fail "Duplicate host: $host"
  seen[$host]=1
  [[ $host != "$source_host" ]] || fail 'Source and target must differ.'
  target="hosts/$host/flake.lock"
  [[ -e $target ]] || fail "Missing $target. Run hkk-update --init $host"
  targets+=("$target")
done

# Check every destination before updating any of them.
for target in "${targets[@]}"; do check_lock "$target"; done
stage=$(mktemp -d .hkk-update.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
for target in "${targets[@]}"; do
  next="$stage/$target"
  mkdir -p -- "${next%/*}"
  if [[ $mode == promote ]]; then
    cp -- "$source_lock" "$next"
  else
    printf 'Updating %s\n' "$target"
    cp -- "$target" "$next"
    nix flake update --reference-lock-file "$target" --output-lock-file "$next" "${inputs[@]}"
  fi
  check_lock "$next"
done

for target in "${targets[@]}"; do
  if cmp -s -- "$stage/$target" "$target"; then
    printf 'Unchanged %s\n' "$target"
  else
    mv -T -- "$stage/$target" "$target"
    printf 'Updated %s\n' "$target"
  fi
done
