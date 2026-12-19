# The by-partuuid link alone cannot disambiguate a cloned GPT.
partition_path() {
  local id=$1 path=/dev/disk/by-partuuid/$1 parent
  [[ -b $path && $(grep -Fxc "$id" <<< "$part_ids") == 1 ]] ||
    fail "Missing or ambiguous PARTUUID: $id"
  parent=$(lsblk -dnro PKNAME "$path") || fail "Cannot identify parent of $path"
  [[ -n $parent && /dev/$parent -ef $disk &&
     $(blkid -p -s PART_ENTRY_UUID -o value "$path") == "$id" ]] ||
    fail "Partition $id does not belong to $disk"
  realpath -e -- "$path"
}

resolve_devices() {
  [[ -b $disk ]] || fail "Rescue disk unavailable: $disk"
  part_ids=$(lsblk -nr --properties-by blkid -o PARTUUID)
  esp=$(partition_path "$esp_id")
  root=$(partition_path "$root_id")
  [[ $(blkid -p -s PART_ENTRY_TYPE -o value "$esp") == c12a7328-f81f-11d2-ba4b-00a0c93ec93b &&
     $(blkid -p -s TYPE -o value "$esp") == vfat ]] || fail "Expected a VFAT ESP on $esp"
  cryptsetup isLuks --type luks2 "$root" || fail "Expected LUKS2 on $root"
  printf 'Rescue disk: %s\nRescue ESP: %s\nRescue LUKS2: %s\n' "$disk" "$esp" "$root"
}

# Inspect only the ESP. Neither command needs the key store or the Rescue password.
inspect_loader() (
  local dir entry='' field value
  if findmnt -rn -S "$esp" >/dev/null; then fail 'Rescue ESP is already mounted'; fi
  dir=$(mktemp -d /run/hkk-rescue.XXXXXXXX)
  trap 'if mountpoint -q "$dir"; then umount "$dir"; fi; rmdir "$dir"' EXIT
  mount -t vfat -o ro,nosuid,nodev,noexec,umask=0077 "$esp" "$dir"
  [[ -s $dir/EFI/systemd/systemd-bootx64.efi && -f $dir/loader/loader.conf ]] ||
    fail 'Rescue boot loader or loader.conf missing'
  while read -r field value || [[ -n $field ]]; do
    [[ $field == default ]] || continue
    [[ -z $entry && $value =~ ^nixos-generation-[1-9][0-9]*-[a-zA-Z0-9._-]+\.efi$ ]] ||
      fail 'Expected one explicit Rescue generation in loader.conf'
    entry=$value
  done < "$dir/loader/loader.conf"
  [[ -n $entry && -f $dir/EFI/Linux/$entry && -s $dir/EFI/Linux/$entry ]] ||
    fail 'Default Rescue generation missing from ESP'
  printf 'Configured entry: %s\n' "$entry"
)
