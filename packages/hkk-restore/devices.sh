online=false
managed=false
browse=false
dry_run=false
verify_store=false

check_top() {
  local uuid
  [[ $(findmnt -rn -M "$top" -o FSTYPE) == btrfs && $(findmnt -rn -M "$top" -o FSROOT) == / ]] || fail 'Mount Btrfs top-level first'
  [[ $(findmnt -rn -R "$top" -o TARGET) == "$top" ]] || fail 'Nested mounts exist'
  [[ $(btrfs inspect-internal rootid "$top") == 5 ]] || fail 'Not subvolid=5'
  if [[ $online == false ]]; then
    uuid=$(findmnt -rn -M "$top" -o UUID)
    [[ -n $uuid ]] || fail 'Cannot identify filesystem UUID'
    [[ $(findmnt -rn -t btrfs -o UUID | grep -Fxc "$uuid") == 1 ]] || fail 'Other mounts of target filesystem exist'
  fi
}

case $cmd in
  open|close)
    lock_session
    shift
    if [[ $cmd == open ]]; then
      open_session "$@"
    else
      [[ $# == 0 ]] || fail 'Usage: hkk-restore close'
      close_session
    fi
    exit 0;;
  list|history|snapshots) browse=true;;
  verify-boot) [[ $# == 1 ]] || fail 'Usage: hkk-restore verify-boot';;
  check|restore|single|undo|resume|purge|repair-boot) ;;
  *) usage; fail 'Unknown action';;
esac

original_args=("$@")
if [[ $cmd == verify-boot ]]; then set -- "$cmd" --online; fi
args=()
for arg in "$@"; do
  case $arg in
    --dry-run)
      [[ $cmd =~ ^(single|restore|undo|purge|repair-boot)$ ]] || fail "No dry run for $cmd"
      dry_run=true;;
    --verify-store)
      [[ $cmd =~ ^(check|restore|undo|repair-boot)$ ]] || fail 'Use --verify-store with check or a boot operation'
      verify_store=true;;
    *) args+=("$arg");;
  esac
done
set -- "${args[@]}"
read_only=false
if [[ $browse == true || $cmd == check || $dry_run == true ]]; then read_only=true; fi

if [[ ${2:-} == --online ]]; then
  [[ $cmd != repair-boot ]] || fail 'Unsupported online action'
  if [[ $cmd == restore && ${5:-} =~ ^(system|combined)$ ]]; then fail 'Boot operations require an offline mount'; fi
  if [[ ${HKK_RESTORE_PRIVATE:-} != 1 ]]; then
    exec unshare --mount --propagation private -- env HKK_RESTORE_PRIVATE=1 "$0" "${original_args[@]}"
  fi

  online=true
  device=$(findmnt -rn -v -M / -t btrfs -o SOURCE) && [[ -b $device ]] || fail 'Cannot identify the mounted Btrfs root device'
  [[ $(findmnt -rn -M /nix -t btrfs -o FSROOT) == /@nix && $(findmnt -rn -v -M /nix -t btrfs -o SOURCE) == "$device" ]] || fail 'Expected /nix mounted from @nix on the root filesystem'

  top=$(mktemp -d /run/hkk-restore.XXXXXX)
  # The registry lock is on this mount. Release it before unmounting.
  trap 'exec 9>&-; if mountpoint -q "$top"; then umount "$top"; fi; rmdir -- "$top"' EXIT
  options=subvolid=5
  if [[ $read_only == true ]]; then options+=,ro,nodev,nosuid,noexec; fi
  mount -t btrfs -o "$options" "$device" "$top"
  shift 2
elif [[ ${2:-} == */* || ( ! -e $session && -n ${2:-} && -d $2 ) ]]; then
  top=$(realpath -e -- "$2")
  [[ $top == /mnt/* ]] || fail 'Expected a separate mount under /mnt'
  [[ $top != /mnt/hkk-restore/* || ! -e $session ]] || fail 'Close the managed session first'
  shift 2
else
  managed=true
  lock_session
  load_session
  verify_mount
  shift
fi

cd /
check_top
if [[ $verify_store == true && $cmd == restore && ! ${3:-} =~ ^(system|combined)$ ]]; then
  fail 'Use --verify-store with check or a boot operation'
fi
if [[ $browse == true ]]; then
  parse_listing "$@"
elif [[ $read_only == true ]]; then
  if [[ $managed == true ]]; then
    matching_plan || fail 'Local plan missing or different. Automatic writes disabled'
    partition_path "$part" >/dev/null || fail 'Root PARTUUID missing or ambiguous'
  fi
else
  if [[ $managed == true ]]; then enable_session_writes "$@"; fi
  [[ $(findmnt -rn -M "$top" -o OPTIONS) == rw,* ]] || fail 'Top-level must be writable'
fi
