# Raspberry Pi 5 family using the native nixos-raspberrypi kernel loader.
validate_pi_target() {
  local target=$1 uuid=$2 source=$3 file plan name root_id wrapper installer
  local base=$top/@nix/store/${target##*/}
  [[ -z $signing_uuid ]] || fail 'Unexpected signing key in Pi journal'
  file=$base/hkk-restore/host.json
  [[ -f $file && $(realpath -e -- "$file") == "$file" ]] || fail 'Missing Pi generation plan'
  name=$(jq -er '.host | strings | select(test("^[a-zA-Z0-9][a-zA-Z0-9_-]*$"))' "$file")
  plan=$(read_plan "$file" "$name") || fail 'Invalid Pi generation plan'
  [[ $(jq -r .firmware.partuuid <<< "$plan") == "$uuid" ]] || fail 'Wrong Pi firmware partition'
  root_id=$(jq -r .root.partuuid <<< "$plan")
  partition_path "$root_id" >/dev/null || fail 'Root PARTUUID missing or ambiguous'
  lsblk -snr -o PARTUUID "$source" | grep -Fx "$root_id" >/dev/null ||
    fail 'Root device does not match the Pi generation'
  file=$top/@nix/var/hkk-restore/host.json
  if [[ -e $file || -L $file ]]; then
    [[ -f $file && $(realpath -e -- "$file") == "$file" &&
       $(read_plan "$file" "$name") == "$plan" ]] || fail 'Conflicting Pi recovery plans'
  fi

  wrapper=$(store_file "$target/bin/switch-to-configuration")
  installer=$(grep -E '^export INSTALL_BOOTLOADER=' "$wrapper" |
    grep -Eo '/nix/store/[0-9a-z]{32}-nixos-generations-builder\.sh -g [0-9]+ -f /boot/firmware -c') ||
    fail 'Expected the Pi kernel loader at /boot/firmware'
  [[ $installer != *$'\n'* ]] || fail 'Ambiguous Pi loader'
  pi_builder=${installer%% *}
  store_executable "$pi_builder" || fail 'Pi generation builder unavailable'
  store_file "$target/kernel-params" >/dev/null || fail 'Missing kernel parameters'
  printf 'Pi firmware partition, generation and installer checked.\n'
}

# The native installer deletes obsolete generations. Restrict its view to a
# temporary image and the read-only store. -g 0 builds only the selected entry.
prepare_pi_boot() {
  local target=$1 dev=$2 rid=$3 image config file line available needed block
  stage=$(mktemp -d /run/hkk-boot.XXXXXXXX)
  trap cleanup_boot EXIT
  mkdir "$stage"/{store,image,esp}
  mount --bind "$top/@nix/store" "$stage/store"
  mount -o remount,bind,ro,exec,nodev,nosuid "$stage/store"
  if ! bwrap --unshare-all --die-with-parent --clearenv --cap-drop ALL \
    --ro-bind "$stage/store" /nix/store --proc /proc --dev /dev --tmpfs /tmp \
    --bind "$stage/image" /boot/firmware --chdir / -- \
    "$pi_builder" -g 0 -f /boot/firmware -c "$target" > "$stage/installer.log" 2>&1; then
    cat "$stage/installer.log" >&2
    fail 'Cannot prepare Raspberry Pi boot files'
  fi
  umount "$stage/store"

  image=$stage/image/nixos/default
  config=$stage/image/config.txt
  file=$(find "$stage/image" ! -type d ! -type f -print -quit)
  [[ -z $file ]] ||
    fail 'Unexpected file type in Pi boot image'
  for file in "$config" "$image"/{kernel.img,initrd,cmdline.txt,system-link,bcm2712-rpi-500.dtb} \
      "$image/overlays/"{README,vc4-kms-v3d.dtbo}; do
    [[ -f $file && -s $file ]] || fail "Missing Pi boot file: $file"
  done
  local params
  params=$(store_file "$target/kernel-params")
  if [[ $(<"$image/system-link") != "$target" ]] ||
     ! grep -Fqx -- "$(<"$params") init=$target/init" "$image/cmdline.txt" ||
     ! cmp -s "$(store_file "$target/kernel")" "$image/kernel.img" ||
     ! cmp -s "$(store_file "$target/initrd")" "$image/initrd"; then
    fail 'Pi image does not match the selected generation'
  fi
  if [[ $(grep -Ec '^[[:space:]]*os_prefix=' "$config") != 1 ]] ||
     ! grep -Fxq 'os_prefix=nixos/default/' "$config" ||
     ! grep -Fxq 'kernel=kernel.img' "$config" ||
     ! grep -Fxq 'initramfs initrd followkernel' "$config"; then
    fail 'Unsupported Pi kernel configuration'
  fi

  # Keep the active directory intact until the replacement has been verified.
  pi_dir=nixos/hkk-${rid:0:13}
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $line == os_prefix=* ]]; then line="os_prefix=$pi_dir/"; fi
    printf '%s\n' "$line"
  done < "$config" > "$stage/config.txt"

  mount -t vfat -o umask=0077,nodev,nosuid,noexec "$dev" "$stage/esp"
  [[ $(findmnt -rn -M "$stage/esp" -o OPTIONS) == rw,* ]] || fail 'Read-only firmware partition'
  [[ ! -e $stage/esp/nixos || -d $stage/esp/nixos ]] || fail 'Invalid firmware directory'
  [[ ! -e $stage/esp/config.txt || -f $stage/esp/config.txt ]] || fail 'Invalid config.txt'
  if [[ -e $stage/esp/$pi_dir ]]; then
    diff -qr -- "$image" "$stage/esp/$pi_dir" || fail 'Conflicting Pi generation directory'
    return
  fi
  block=$(stat -f -c %S "$stage/esp")
  available=$(df -B1 --output=avail "$stage/esp" | tail -1)
  needed=$(du -sb "$image" | cut -f1)
  needed=$((needed + block * ($(find "$image" -type f -printf . | wc -c) + 8)))
  if [[ -d $stage/esp/.hkk-$rid.tmp ]]; then
    available=$((available + $(du -sB1 "$stage/esp/.hkk-$rid.tmp" | cut -f1)))
  fi
  (( available >= needed )) || fail 'Insufficient space on Pi firmware partition'
}

publish_pi_boot() {
  local image=$stage/image/nixos/default dest=$stage/esp/$pi_dir
  local pending=$stage/esp/.hkk-$1.tmp tmp=$stage/esp/.hkk-$1.txt
  if [[ ! -e $dest ]]; then
    mkdir -p "$stage/esp/nixos"
    cp -RT -- "$image" "$pending"
    sync -f "$stage/esp"
    diff -qr -- "$image" "$pending" || fail 'Pi boot file verification failed'
    mv -T -- "$pending" "$dest"
    sync -f "$stage/esp"
  fi
  if cmp -s "$stage/config.txt" "$stage/esp/config.txt"; then return; fi
  cp -T -- "$stage/config.txt" "$tmp"
  sync -f "$tmp"
  cmp -s "$stage/config.txt" "$tmp" || fail 'Pi config verification failed'
  mv -fT -- "$tmp" "$stage/esp/config.txt"
  sync -f "$stage/esp"
  cmp -s "$stage/config.txt" "$stage/esp/config.txt" || fail 'Pi config publication failed'
}
