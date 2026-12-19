state=$top/@nix/var/hkk-snapshots
journal=$state/.restore.json
archive=$state/.restores
gc=$top/@nix/var/nix/gcroots/hkk-restores

lock_registry() {
  if [[ $browse == true && ! -e $state ]]; then
    # Standalone Snapper snapshots need no hkk-rebuild registry.
    [[ $cmd == snapshots ]] || { empty_listing; exit 0; }
    return 0
  fi
  [[ -d $state && $(realpath -e -- "$state") == "$state" ]] || fail 'Transaction registry not found'
  [[ ! -L $state/transaction.lock ]] || fail 'Unexpected lock symlink'
  [[ ! -e $state/transaction.lock || -f $state/transaction.lock ]] || fail 'Invalid transaction lock'
  if [[ $cmd != snapshots && $cmd != list ]]; then
    [[ ! -L $journal && ! -L $archive ]] || fail 'Unexpected registry symlink'
  fi
  if [[ $browse == false ]]; then
    [[ $(realpath -m -- "$gc") == "$gc" ]] || fail 'Unexpected GC root path'
    [[ ! -e $archive || -d $archive ]] || fail 'Invalid restore archive directory'
  fi
  if [[ $read_only == true ]]; then
    if [[ -f $state/transaction.lock ]]; then
      exec 9<"$state/transaction.lock"
      flock -sn 9 || fail 'Registry locked'
    fi
  else
    exec 9>>"$state/transaction.lock"
    flock -n 9 || fail 'Registry locked'
  fi
  [[ $browse == true || ! -e $state/.gc.json ]] || fail 'GC maintenance unfinished'
}

lock_registry

# Keep the live journal (and the rebuild guard) until the new mounts are proven.
if [[ $browse == false && -e $journal ]]; then
  [[ -f $journal ]] || fail 'Invalid restore journal'
  pending_status=$(jq -ser 'if length == 1 then .[0].status else error("Invalid journal") end' "$journal")
  case $pending_status in
    awaiting-boot|complete)
      [[ $cmd == verify-boot || $cmd == check ]] || fail 'Restore awaiting boot verification. Reboot or inspect hkk-restore-verify.service.';;
    restoring|installing)
      [[ $cmd == resume || $cmd == check ]] || fail 'Interrupted restore: inspect history and use resume';;
    *) fail 'Unknown restore journal status';;
  esac
  if [[ $cmd == check ]]; then printf 'Pending restore: %s\n' "$pending_status"; fi
fi

save_record() {
  local dest=$1 tmp
  shift
  tmp=$(mktemp "$state/.restore.XXXXXX") || return 1

  if ! jq "$@" > "$tmp" || ! sync -f "$tmp" || ! mv -T -- "$tmp" "$dest"; then
    rm -f -- "$tmp"
    return 1
  fi

  sync -f "$state"
}

save() {
  save_record "$journal" "$@"
}

update() {
  local filter=$1
  shift
  save "$@" "($filter)|.updated_at=(now|todateiso8601)" "$journal"
}

archive_restore() {
  local dest=$archive/$1.json
  [[ ! -e $dest && ! -L $dest ]] || fail 'Restore history entry already exists'
  # Keep the rebuild guard in place until both writes are durable.
  reconcile_rebuild "$1"
  mv -T -- "$journal" "$dest"
  sync -f "$state"
  printf 'Restore complete: %s\n' "$1"
}
