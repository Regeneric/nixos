# Match the active, short-form GPT entry created by efibootmgr. Never select
# a Boot#### by its display name or a previously cached number alone.
read_firmware() {
  local entries line path number start size hd loader
  entries=$(efibootmgr) || fail 'Cannot read UEFI boot variables'
  number=$(blkid -p -o value -s PART_ENTRY_NUMBER "$esp")
  start=$(blkid -p -o value -s PART_ENTRY_OFFSET "$esp")
  size=$(blkid -p -o value -s PART_ENTRY_SIZE "$esp")
  # blkid reports 512-byte sectors. UEFI uses logical blocks.
  local sector
  sector=$(blockdev --getss "$esp")
  printf -v hd 'hd(%s,gpt,%s,0x%x,0x%x)/' "$number" "$esp_id" \
    "$((start * 512 / sector))" "$((size * 512 / sector))"
  loader='\efi\systemd\systemd-bootx64.efi'
  boot_id=
  boot_next=
  boot_order=
  while IFS= read -r line; do
    case $line in
      BootOrder:*) boot_order=${line#BootOrder: } ;;
      BootNext:*)
        [[ $line =~ ^BootNext:[[:space:]]+([[:xdigit:]]{4})$ ]] || fail 'Invalid BootNext'
        boot_next=${BASH_REMATCH[1]^^}
        ;;
      Boot????\*\ hkk-rescue$'\t'*)
        path=${line#*$'\t'}
        [[ ${path,,} == "$hd$loader" || ${path,,} == "${hd}file($loader)" ]] || continue
        [[ -z $boot_id ]] || fail 'Multiple matching Rescue boot entries'
        boot_id=${line:4:4}
        [[ $boot_id =~ ^[[:xdigit:]]{4}$ ]] || fail 'Invalid boot entry number'
        boot_id=${boot_id^^}
        ;;
    esac
  done <<< "$entries"
  [[ -n $boot_id || ${1:-} == optional ]] ||
    fail 'No active hkk-rescue UEFI entry for the configured ESP and loader'
}

register_rescue() {
  local order id
  read_firmware optional
  order=$boot_order
  [[ $order =~ ^[[:xdigit:]]{4}(,[[:xdigit:]]{4})*$ ]] || fail 'Cannot preserve BootOrder'
  if [[ -z $boot_id ]]; then
    efibootmgr -q -C -d "$disk" -p "$(blkid -p -o value -s PART_ENTRY_NUMBER "$esp")" \
      -L hkk-rescue -l '\EFI\systemd\systemd-bootx64.efi'
    read_firmware
    [[ $boot_order == "$order" ]] || fail 'BootOrder changed during registration'
  fi
  # Some firmware discards unlisted entries on the next normal boot.
  id=$boot_id
  if [[ ,${order^^}, != *",$id,"* ]]; then
    efibootmgr -q -o "$order,$id"
    read_firmware
    [[ $boot_id == "$id" && ${boot_order^^} == "${order^^},$id" ]] ||
      fail 'Failed to append Rescue to BootOrder'
  fi
}

cancel_next() {
  # Only undo the one-shot setting made by this invocation.
  if efibootmgr | grep -Fx "BootNext: $selected" >/dev/null; then
    efibootmgr -q -N || printf 'WARNING: Cannot clear BootNext %s\n' "$selected" >&2
  fi
}

reboot_rescue() {
  [[ -z $boot_next || $boot_next == "$boot_id" ]] ||
    fail "Another one-shot boot is pending (Boot$boot_next)"
  if [[ $dry_run == true ]]; then
    printf 'Would reboot once via Boot%s. No changes made.\n' "$boot_id"
    return
  fi
  selected=$boot_id
  if [[ -z $boot_next ]]; then
    trap cancel_next EXIT
    efibootmgr -q -n "$selected"
  fi
  read_firmware
  [[ $boot_id == "$selected" && $boot_next == "$selected" ]] ||
    fail 'Could not verify the one-shot boot setting'
  systemctl reboot || fail 'Failed to request reboot'
  trap - EXIT
}
