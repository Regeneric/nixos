validate_source() {
  local c=$1 n=$2 id=$3 phase=$4 system=$5 dir xml

  [[ $n =~ ^[1-9][0-9]*$ ]] || fail 'Invalid snapshot number'

  if [[ $c == root ]]; then
    dir=$top/@snapshots/$n
  else
    dir=$top/@home_snapshots/$n
  fi

  xml=$dir/info.xml

  [[ -f $xml && -d $dir/snapshot && ! -L $xml &&
     $(realpath -e -- "$dir/snapshot") == "$dir/snapshot" ]] || fail 'Snapshot files missing or unsafe'
  if grep -aq '<!DOCTYPE' "$xml"; then fail 'Unexpected DTD in snapshot metadata'; fi
  subid "$dir/snapshot" >/dev/null || fail 'Snapshot is not a subvolume'
  [[ $(xmlstarlet sel -t -v '/snapshot/num' "$xml") == "$n" ]] || fail 'Snapshot number mismatch'
  [[ $(xmlstarlet sel -t -v '/snapshot/type' "$xml") == "$phase" ]] || fail 'Snapshot phase mismatch'

  if [[ $phase != single ]]; then
    [[ $(xmlstarlet sel -t -v '/snapshot/userdata[key="transaction_id"]/value' "$xml") == "$id" ]] || fail 'Snapshot transaction mismatch'
    [[ $(xmlstarlet sel -t -v '/snapshot/userdata[key="system"]/value' "$xml") == "$system" ]] || fail 'Snapshot system mismatch'
  fi

  [[ $(btrfs property get -ts "$dir/snapshot" ro) == ro=true ]] || fail 'Source is not read-only'

  printf '%s\n' "$dir/snapshot"
}

# Read a single public plan. The restore engine currently uses five fixed
# subvolume paths; reject incompatible layouts before opening any device.
read_plan() {
  jq -ecsS --arg host "$2" '
    def uuid: type == "string" and test("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$");
    select(length == 1) | .[0] |
    (if .schemaVersion == 1 and (has("firmware") | not) then .efi
     elif .schemaVersion == 2 and (has("efi") | not) and (has("secureBootLuks") | not)
       and .firmware.loader == "raspberrypi-kernel" and .firmware.mountpoint == "/boot/firmware"
     then .firmware else empty end) as $boot |
    select(.host == $host and
      (has("secureBootLuks") == false or (.secureBootLuks | type == "boolean")) and
      .root.filesystem == "btrfs" and (.root.partuuid | uuid) and
      (.root.encrypted | type == "boolean") and
      (if .root.encrypted then (.root.mapper | type == "string" and length > 0)
       else .root.mapper == null end) and
      $boot.filesystem == "vfat" and ($boot.partuuid | uuid) and
      $boot.partuuid != .root.partuuid and
      ($boot.mountpoint | type == "string" and startswith("/")) and
      .subvolumes == {root:"@root",home:"@home",nix:"@nix",
                      snapshots:"@snapshots",homeSnapshots:"@home_snapshots"})
  ' < "$1"
}

efi_type=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
pi_type=ebd0a0a2-b9e5-4433-87c0-68b6b72699c7

# A by-partuuid symlink alone can hide a duplicate UUID on another disk.
partition_path() {
  local id=$1 path=/dev/disk/by-partuuid/$1 ids
  [[ -b $path ]] || return 1
  ids=$(lsblk -nr -o PARTUUID) || return 1
  [[ $(grep -Fxc "$id" <<< "$ids") == 1 ]] || return 1
  [[ $(blkid -p -s PART_ENTRY_UUID -o value "$path") == "$id" ]] || return 1
  realpath -e -- "$path"
}

check_target() {
  local name profile number
  printf 'Btrfs top level: %s\nRegistry: %s\n' "$top" "$state"
  for name in @root @home @nix @snapshots @home_snapshots; do
    number=$(subid "$top/$name") || fail "Missing or invalid $name"
    printf '  %s (ID %s)\n' "$name" "$number"
  done
  if [[ $online == true ]]; then
    printf 'Active: %s\nBooted: %s\n' "$(readlink -e /run/current-system || echo unknown)" \
      "$(readlink -e /run/booted-system || echo unknown)"
  fi
  profile=$(previous_profile)
  [[ -n $profile ]] || fail 'Cannot check the profile. Snapshot-only recovery is still possible.'
  validate_closure "$profile"
  printf 'Use restore or single with --dry-run to check a particular snapshot.\n'
}

# Invoked by systemd on the restored host. Only the live mounts can confirm a
# restore, even when the new subvolumes already have the expected names on disk.
verify_boot() {
  local rid boot prepared fs mode c point expected actual target number link
  [[ -f $journal ]] || return 0
  rid=$(jq -er .restore_id "$journal")
  valid_id "$rid" || fail 'Invalid restore ID'
  # A crash after marking complete but before renaming the journal needs only
  # the final archive move. Never replay a completed transaction.
  if [[ $pending_status == complete ]]; then
    if ! jq -e '.mode == "repair-boot" and .phase == "repair" and .volumes == {}' "$journal" >/dev/null; then
      boot=$(jq -er .verified_boot_id "$journal")
      prepared=$(jq -er .prepared_boot_id "$journal")
      valid_id "$boot" && valid_id "$prepared" && [[ $boot != "$prepared" ]] ||
        fail 'Missing evidence of boot verification'
    fi
    archive_restore "$rid"
    return 0
  fi

  jq -e '
    .restore_version == 1 and .status == "awaiting-boot" and
    (.volumes | keys) == ({
      root:["root"], home:["home"], both:["home","root"],
      system:["root"], combined:["home","root"]
    }[.mode]) and
    all(.volumes[]; .done == true and (.new_id | test("^[1-9][0-9]*$")))
  ' "$journal" >/dev/null || fail 'Invalid boot verification record'

  boot=$(cat /proc/sys/kernel/random/boot_id)
  prepared=$(jq -er .prepared_boot_id "$journal")
  valid_id "$boot" || fail 'Invalid current boot ID'
  valid_id "$prepared" || fail 'Invalid recorded boot ID'
  [[ $boot != "$prepared" ]] || fail 'A reboot is required before verification'

  fs=$(jq -er .filesystem_uuid "$journal")
  valid_id "$fs" || fail 'Invalid recorded filesystem UUID'
  [[ $(findmnt -rn -M /nix -t btrfs -o UUID) == "$fs" ]] ||
    fail 'Unexpected Btrfs filesystem for /nix'
  for c in root home; do
    expected=$(jq -r --arg c "$c" '.volumes[$c].new_id // empty' "$journal")
    [[ -n $expected ]] || continue
    point=/
    if [[ $c == home ]]; then point=/home; fi
    [[ $(findmnt -rn -M "$point" -t btrfs -o UUID) == "$fs" &&
       $(findmnt -rn -M "$point" -t btrfs -o FSROOT) == "/@$c" ]] ||
      fail "Unexpected mount for $point"
    actual=$(btrfs inspect-internal rootid "$point")
    [[ $actual == "$expected" && $(subid "$top/@$c") == "$expected" ]] ||
      fail "$point: expected subvolume ID $expected, mounted $actual"
  done

  mode=$(jq -er .mode "$journal")
  if [[ $mode == system || $mode == combined ]]; then
    target=$(jq -er .system "$journal")
    number=$(jq -er .generation "$journal")
    link=$(readlink "$profiles/system")
    [[ $number =~ ^[1-9][0-9]*$ && ${link##*/} == "system-$number-link" &&
       $(readlink -e "$profiles/system") == "$target" &&
       $(readlink -e /run/booted-system) == "$target" &&
       $(readlink -e /run/current-system) == "$target" ]] ||
      fail "Expected profile, booted and active system to match generation $number"
    require_restore_protocol "$target"
  fi

  update '.status="complete" | .verified_boot_id=$boot | .verified_at=(now|todateiso8601)' --arg boot "$boot"
  archive_restore "$rid"
}
