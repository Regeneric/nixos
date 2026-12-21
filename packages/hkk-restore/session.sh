session=/run/hkk-restore/session.json

lock_session() {
  install -d -m 0700 /run/hkk-restore
  exec 8>>/run/hkk-restore/session.lock
  flock -n 8 || fail 'Another session command is running'
}

session_paths() {
  [[ $host =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || fail 'Invalid host name'
  top=/mnt/hkk-restore/$host
  mapper=hkk-restore-$host
  if [[ $encrypted == true ]]; then
    device=/dev/mapper/$mapper
  else
    device=/dev/disk/by-partuuid/$part
  fi
}

save_session() {
  local tmp
  tmp=$(mktemp /run/hkk-restore/.session.XXXXXX)
  jq -n --arg host "$host" --arg part "$part" --argjson encrypted "$encrypted" \
    --arg seq "$seq" --arg mount "$mount_id" --arg digest "$digest" \
    '{host:$host,partuuid:$part,encrypted:$encrypted,diskSeq:$seq,mountID:$mount,planHash:$digest}' > "$tmp"
  mv -T -- "$tmp" "$session"
}

load_session() {
  [[ -f $session && ! -L $session ]] || fail 'No session. Use hkk-restore open HOST or specify TOP'
  host=$(jq -er .host "$session")
  part=$(jq -er .partuuid "$session")
  valid_id "$part" || fail 'Invalid session PARTUUID'
  encrypted=$(jq -er '.encrypted | booleans | tostring' "$session")
  seq=$(jq -er .diskSeq "$session")
  mount_id=$(jq -er .mountID "$session")
  digest=$(jq -er .planHash "$session")
  session_paths
}

# Disk sequence numbers change if a mapper is closed and its name is reused.
verify_device() {
  [[ -b $device && -n $seq && $(blockdev --getdiskseq "$device") == "$seq" ]] ||
    fail 'Session device missing or replaced'
}

verify_mount() {
  local mounted
  verify_device
  mounted=$(findmnt -rn -v -M "$top" -o SOURCE)
  [[ -n $mount_id && $(findmnt -rn -M "$top" -o ID) == "$mount_id" &&
     $mounted -ef $device ]] ||
    fail 'Session mount missing or replaced'
}

plan_hash() {
  local result
  result=$(sha256sum <<< "$1") || return 1
  printf '%s\n' "${result%% *}"
}

# Compare with the last published plan on the target, never with Rescue's /nix.
matching_plan() {
  local file=$top/@nix/var/hkk-restore/host.json plan
  [[ -f $file && $(realpath -e -- "$file") == "$file" ]] || return 1
  plan=$(read_plan "$file" "$host") || return 1
  [[ $(plan_hash "$plan") == "$digest" ]]
}

cleanup_open() {
  if [[ -n $mount_id ]]; then
    verify_mount
    umount -- "$top" || return 1
  fi
  if [[ $opened == true ]]; then
    cryptsetup close "$mapper" || return 1
  fi
  rmdir -- "$top"
}

open_session() {
  local file plan root_dev boot_id boot_dev boot_type=$efi_type label=EFI
  [[ $# == 1 || ( $# == 3 && $2 == --plan ) ]] || fail 'Usage: hkk-restore open HOST [--plan FILE]'
  [[ ! -e $session ]] || fail 'A session is already open'
  host=$1
  [[ $host =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || fail 'Invalid host name'
  file=${3:-/etc/hkk-restore/hosts/$host.json}
  plan=$(read_plan "$file" "$host") || fail "Invalid or unsupported recovery plan: $file"
  digest=$(plan_hash "$plan")
  part=$(jq -r .root.partuuid <<< "$plan")
  encrypted=$(jq -r .root.encrypted <<< "$plan")
  boot_id=$(jq -r '(.efi // .firmware).partuuid' <<< "$plan")
  if [[ $(jq -r .schemaVersion <<< "$plan") == 2 ]]; then
    boot_type=$pi_type
    label='Raspberry Pi firmware'
  fi
  session_paths

  root_dev=$(partition_path "$part") || fail "Root PARTUUID missing or ambiguous: $part"
  local holders
  holders=$(ls -A "/sys/class/block/${root_dev##*/}/holders")
  [[ -z $holders ]] || fail 'Root partition already in use'
  if findmnt -rn -S "$root_dev" >/dev/null; then fail 'Root partition already mounted'; fi
  [[ $encrypted != true || ( ! -e $device && ! -L $device ) ]] || fail "Mapper $mapper already exists"

  install -d -m 0700 /mnt/hkk-restore
  mkdir -m 0700 -- "$top" || fail "Mount directory already exists: $top"
  # The EXIT handler may run after this function's locals are gone.
  opened=false
  mount_id=
  trap cleanup_open EXIT
  if [[ $encrypted == true ]]; then
    cryptsetup isLuks "$root_dev" || fail 'Expected a LUKS partition'
    cryptsetup open --type luks --disable-external-tokens "$root_dev" "$mapper"
    opened=true
  fi
  seq=$(blockdev --getdiskseq "$device")
  [[ $(blkid -p -s TYPE -o value "$device") == btrfs ]] || fail 'Expected Btrfs'
  mount -t btrfs -o ro,rescue=nologreplay,subvolid=5,nodev,nosuid,noexec "$device" "$top"
  mount_id=$(findmnt -rn -M "$top" -o ID)
  verify_mount
  check_top
  [[ $(findmnt -rn -M "$top" -o OPTIONS) == ro,* ]] || fail 'Expected read-only mount'
  [[ ! -L $top/@nix ]] || fail 'Invalid @nix subvolume'
  subid "$top/@nix" >/dev/null || fail 'Missing @nix subvolume'
  if ! matching_plan; then
    printf 'WARNING: Local plan missing or different. Session restricted to inspection.\n' >&2
  fi
  if boot_dev=$(partition_path "$boot_id") &&
     [[ $(blkid -p -s PART_ENTRY_TYPE -o value "$boot_dev") == "$boot_type" &&
        $(blkid -p -s TYPE -o value "$boot_dev") == vfat ]]; then
    printf '%s partition: %s (detected only)\n' "$label" "$boot_dev"
  else
    printf 'WARNING: %s partition missing, ambiguous or invalid.\n' "$label" >&2
  fi
  save_session
  trap - EXIT
  printf 'Opened %s read-only at %s\n' "$host" "$top"
}

close_session() {
  load_session
  if mountpoint -q "$top"; then
    verify_mount
    umount -- "$top"
  fi
  if [[ $encrypted == true && -b $device ]]; then
    verify_device
    cryptsetup close "$mapper"
  fi
  if [[ -d $top ]]; then rmdir -- "$top"; fi
  rm -- "$session"
  printf 'Closed %s\n' "$host"
}

# A fresh mount is needed to replay the Btrfs log before writes. Do not
# carry open journal files or a working directory across this transition.
session_readonly() {
  exec 9>&-
  verify_mount
  if ! mount -o remount,ro,nodev,nosuid,noexec "$top" ||
     [[ $(findmnt -rn -M "$top" -o OPTIONS) != ro,* ]]; then
    fail 'Cannot return to read-only mode. Run hkk-restore close'
  fi
}

enable_session_writes() {
  case $cmd in
    restore)
      [[ $# == 3 && $2 =~ ^(pre|post)$ && $3 =~ ^(root|home|both|system|combined)$ ]] || fail 'Expected TRANSACTION pre|post root|home|both|system|combined'
      valid_id "$1" || fail 'Invalid transaction ID';;
    repair-boot)
      [[ $# == 0 || ( $# == 2 && $1 == --generation && $2 =~ ^[1-9][0-9]*$ ) ]] ||
        fail 'Expected repair-boot [--generation N]';;
    single) [[ $# == 2 && $1 =~ ^(root|home)$ && $2 =~ ^[1-9][0-9]*$ ]] || fail 'Expected root|home NUMBER';;
    undo)
      [[ $# == 1 ]] || fail 'Expected a restore ID'
      valid_id "$1" || fail 'Invalid restore ID';;
    purge)
      [[ $# == 2 && $2 == --yes ]] || fail 'Expected RESTORE-ID --yes'
      valid_id "$1" || fail 'Invalid restore ID';;
    resume) [[ $# == 0 ]] || fail 'Unexpected arguments';;
    *) fail 'Unsupported session command';;
  esac
  matching_plan || fail 'Local plan missing or different. Automatic writes disabled'
  partition_path "$part" >/dev/null || fail 'Root PARTUUID missing or ambiguous'
  umount -- "$top"
  if ! mount -t btrfs -o rw,subvolid=5,nodev,nosuid,noexec "$device" "$top"; then
    fail 'Writable mount failed. Close the session and reopen it'
  fi
  mount_id=$(findmnt -rn -M "$top" -o ID)
  trap session_readonly EXIT
  save_session
  verify_mount
  check_top
  matching_plan || fail 'Recovery plan changed after log replay'
}
