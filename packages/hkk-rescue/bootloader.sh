# Run the pinned Rescue installer on the PC with just one trusted store path.
# Its garbage collector and signing key never operate on the real ESP.
stage_boot() {
  local image=$stage/image file public certificate
  local -a entries kernels initrds
  for file in "$keys/db.key" "$keys/db.pem"; do
    [[ -s $file && -f $file && $(realpath -e "$file") == "$file" && -O $file ]] ||
      fail "Missing or unsafe signing material: $file"
  done
  public=$(openssl pkey -in "$keys/db.key" -passin pass: -pubout)
  certificate=$(openssl x509 -in "$keys/db.pem" -pubkey -noout)
  [[ -n $public && $public == "$certificate" ]] || fail 'Secure Boot signing key mismatch'
  printf 'timeout 5\neditor no\n' > "$stage/loader.conf"
  ln -sT "$target" "$stage/system-$generation-link"
  "$lzbt" install --system x86_64-linux --systemd "$boot_systemd" \
    --systemd-boot-loader-config "$stage/loader.conf" --allow-unsigned false \
    --private-key "$keys/db.key" --public-key "$keys/db.pem" \
    "$image" "$stage/system-$generation-link"

  entries=("$image/EFI/Linux/nixos-generation-$generation-"*.efi)
  kernels=("$image"/EFI/nixos/kernel-*.efi)
  initrds=("$image"/EFI/nixos/initrd-*.efi)
  [[ ${#entries[@]} == 1 && ${#kernels[@]} == 1 && ${#initrds[@]} == 1 &&
     ${entries[0]} != *-specialisation-* ]] || fail 'Unexpected Lanzaboote generation'
  for file in "${entries[0]}" "$image/EFI/systemd/systemd-bootx64.efi" "$image/EFI/BOOT/BOOTX64.EFI"; do
    sbverify --cert "$keys/db.pem" "$file" >/dev/null || fail "Invalid EFI signature: $file"
  done
  entry=${entries[0]##*/}
  printf 'default %s\n' "$entry" >> "$image/loader/loader.conf"
  boot_files=("${kernels[0]}" "${initrds[0]}" "${entries[0]}"
    "$image/EFI/BOOT/BOOTX64.EFI" "$image/EFI/systemd/systemd-bootx64.efi")
}

check_esp_space() {
  local image=$stage/image file dest available needed=0
  for file in "${boot_files[@]}" "$image/loader/loader.conf"; do
    [[ -f $file && -s $file && ! -L $file ]] || fail "Invalid staged file: $file"
    dest=$stage/esp/${file#"$image/"}
    [[ ! -d $dest ]] || fail "Unexpected directory: $dest"
    if ! cmp -s "$file" "$dest"; then
      needed=$((needed + $(stat -c %s "$file") + 65536))
    fi
  done
  available=$(df -B1 --output=avail "$stage/esp" | tail -1)
  (( available >= needed )) || fail 'Insufficient space on Rescue ESP'
}

publish_file() {
  local file=$1 dest=$stage/esp/${1#"$stage/image/"} tmp
  if cmp -s "$file" "$dest"; then return; fi
  mkdir -p -- "${dest%/*}"
  tmp=$(mktemp "${dest%/*}/.hkk-rescue.XXXXXXXX")
  cp -T -- "$file" "$tmp"
  sync -f "$tmp"
  cmp -s "$file" "$tmp" || fail "Failed to verify staged copy of $dest"
  mv -fT -- "$tmp" "$dest"
  sync -f "$dest"
}
