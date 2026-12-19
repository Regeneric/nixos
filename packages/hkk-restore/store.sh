# Never follow an absolute /nix/store link into the rescue environment.
store_file() {
  local logical=$1 path link depth
  for ((depth=0; depth<32; depth++)); do
    logical=$(realpath -ms -- "$logical") || return 1
    [[ $logical == /nix/store/* ]] || return 1
    path=$top/@nix/${logical#/nix/}
    [[ $(realpath -e -- "${path%/*}") == "${path%/*}" ]] || return 1
    if [[ ! -L $path ]]; then
      [[ -f $path && -s $path ]] || return 1
      printf '%s\n' "$path"
      return 0
    fi
    link=$(readlink -- "$path") || return 1
    if [[ $link == /* ]]; then logical=$link; else logical=${logical%/*}/$link; fi
  done
  return 1
}

require_restore_protocol() {
  local marker=$top/@nix/store/${1##*/}/hkk-restore-version
  [[ -f $marker && $(realpath -e -- "$marker") == "$marker" && $(<"$marker") == 1 ]] ||
    fail 'Target generation does not support automatic restore verification (protocol 1)'
}

# The mount may be noexec. Inspect the bits without running target code.
store_executable() {
  local path bits
  path=$(store_file "$1") || return 1
  bits=$(stat -c %a -- "$path") || return 1
  (( (8#$bits & 0111) != 0 ))
}

usable_profile() {
  [[ $1 =~ ^/nix/store/[0-9a-z]{32}-[a-zA-Z0-9+._?=-]+$ ]] &&
    store_executable "$1/bin/switch-to-configuration"
}

previous_profile() {
  local dir=$top/@nix/var/nix/profiles link previous
  if [[ -d $dir && $(realpath -e -- "$dir") == "$dir" ]] &&
     link=$(readlink "$dir/system") &&
     [[ $link =~ ^(/nix/var/nix/profiles/)?system-[0-9]+-link$ ]] &&
     previous=$(readlink "$dir/${link##*/}") && usable_profile "$previous"; then
    printf '%s\n' "$previous"
  else
    printf 'WARNING: System profile missing or unusable. No previous generation can be pinned.\n' >&2
  fi
}

validate_closure() {
  local target=$1 base=$top/@nix db uri paths item
  local -a features=(--extra-experimental-features 'nix-command read-only-local-store')
  usable_profile "$target" || fail 'Missing or invalid switch-to-configuration'
  if [[ $online == true ]]; then
    # The daemon handles concurrent access to the live database.
    uri=daemon
  else
    db=$base/var/nix/db/db.sqlite
    [[ -f $db && $(realpath -e -- "$db") == "$db" &&
       $(realpath -e -- "$base/store") == "$base/store" ]] || fail 'Missing or unsafe Nix Store database'
    [[ ! -s $db-wal && ! -s $db-journal ]] || fail 'Pending database changes: offline integrity checks unavailable'
    [[ $base != *['&?%#']* ]] || fail 'Unsupported character in mount path'
    uri="local?real=$base/store&state=$base/var/nix&read-only=true"
  fi
  paths=$(nix-store "${features[@]}" --store "$uri" --query --requisites "$target") ||
    fail 'Cannot query the selected generation in the target Nix Store'
  [[ -n $paths ]] || fail 'Empty closure'
  while IFS= read -r item; do
    [[ $item =~ ^/nix/store/[0-9a-z]{32}-[^/]+$ &&
       ( -e $base/store/${item##*/} || -L $base/store/${item##*/} ) ]] ||
      fail "Missing store path: $item"
  done <<< "$paths"
  printf 'Registered generation and dependencies present: %s\n' "$target"
  if [[ $verify_store == true ]]; then
    nix "${features[@]}" --offline --store "$uri" store verify --no-trust --recursive "$target" ||
      fail 'Nix Store integrity check failed'
    printf 'Closure contents verified.\n'
  fi
}
