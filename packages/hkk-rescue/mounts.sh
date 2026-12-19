close_keys() {
  if mountpoint -q "$stage/key"; then umount "$stage/key" || return 1; fi
  if [[ $keys_open == true ]]; then
    cryptsetup close "$key_mapper" || return 1
    keys_open=false
  fi
}

cleanup_deployment() {
  local dir failed=false
  close_keys || failed=true
  for dir in "$stage/esp" "$stage/target/nix" "$stage/top"; do
    if mountpoint -q "$dir"; then umount "$dir" || failed=true; fi
  done
  if [[ $root_open == true ]]; then cryptsetup close "$mapper" || failed=true; fi
  if [[ $failed == true ]]; then
    printf 'ERROR: Cleanup incomplete. Check %s, %s and %s\n' "$mapper" "$key_mapper" "$stage" >&2
    return 1
  fi
  # Only remove files staged on the PC, never recurse into the mounted target.
  rm -rf -- "$stage/image"
  rm -f -- "$stage/loader.conf" "$stage"/system-*-link
  rmdir "$stage"/{esp,key,top,target/nix,target} "$stage"
}

open_rescue() {
  local key=$stage/key/$mapper.key manifest=$stage/key/volumes.tsv loops
  local -a options=()
  [[ $dry_run == false ]] || options+=(--readonly)
  [[ ! -e /dev/mapper/$mapper && ! -e /dev/mapper/$key_mapper ]] ||
    fail 'Rescue mapping already active'
  [[ -f $key_image && $(realpath -e "$key_image") == "$key_image" &&
     $(stat -c %u "$key_image") == 0 && -s $policy ]] ||
    fail 'Missing or unsafe Rescue key store or PCR policy'
  loops=$(losetup -lnO NAME -j "$key_image")
  [[ -z $loops ]] || fail 'Rescue key store is already in use'
  cryptsetup isLuks --type luks2 "$key_image" || fail 'Invalid Rescue key store'
  systemd-cryptsetup attach "$key_mapper" "$key_image" none \
    "readonly,tpm2-device=auto,tpm2-pcrlock=$policy,headless=yes,password-cache=no"
  keys_open=true
  mount -t ext4 -o ro,noload,nosuid,nodev,noexec "/dev/mapper/$key_mapper" "$stage/key"
  [[ -f $manifest && ! -L $manifest && -f $key && ! -L $key &&
     $(stat -c '%u:%a:%s' "$key") == 0:400:64 ]] || fail 'Invalid Rescue key or manifest'
  local uuid
  uuid=$(cryptsetup luksUUID "$root")
  grep -Fx -- "$mapper"$'\t'"/dev/disk/by-partuuid/$root_id"$'\t'"$uuid" "$manifest" >/dev/null ||
    fail 'Rescue key store does not match the target LUKS UUID and PARTUUID'
  cryptsetup open --type luks2 --disable-external-tokens "${options[@]}" \
    --key-file "$key" "$root" "$mapper"
  root_open=true
  close_keys || fail 'Could not close the Rescue key store'
}

mount_rescue() {
  local opts=rw esp_opts=rw sub
  if [[ $dry_run == true ]]; then opts=ro,rescue=nologreplay; esp_opts=ro; fi
  if findmnt -rn -S "$esp" >/dev/null; then fail 'Rescue ESP is already mounted'; fi
  open_rescue
  mount -t btrfs -o "$opts,subvolid=5,compress=zstd:3,noatime,nodev,nosuid,noexec" \
    "/dev/mapper/$mapper" "$stage/top"
  for sub in @root @nix @var_log; do
    [[ -d $stage/top/$sub && ! -L $stage/top/$sub ]] || fail "Missing Rescue subvolume: $sub"
    btrfs subvolume show "$stage/top/$sub" >/dev/null || fail "Invalid Rescue subvolume: $sub"
  done
  mount --bind "$stage/top/@nix" "$stage/target/nix"
  mount -t vfat -o "$esp_opts,umask=0077,nodev,nosuid,noexec" "$esp" "$stage/esp"
  fs_uuid=$(findmnt -rn -M "$stage/top" -o UUID)
  [[ -n $fs_uuid ]] || fail 'Unknown Rescue filesystem UUID'
  state=$stage/target/nix/var/hkk-rescue
  profiles=$stage/target/nix/var/nix/profiles
  for sub in "$state" "$profiles" "$stage/target/nix/store" "$stage/target/nix/var/nix/db" \
             "$stage/top/@root/etc"; do
    [[ $(realpath -m "$sub") == "$sub" ]] || fail "Unsafe directory: $sub"
  done
}
