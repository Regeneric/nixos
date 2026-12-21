profiles=$top/@nix/var/nix/profiles
signing_image=$top/@nix/var/secrets/secureboot.luks
signing_uuid=
signing_mapper=
generation=
boot_backend=efi
boot_description=signed

boot_mode() {
  [[ $1 == system || $1 == combined || $1 == repair-boot ]]
}

# The original transaction journal calls the boot partition "efi".
# Retain the field for resume and undo, including pre-upgrade journals.
resolve_efi() {
  [[ $online == false ]] || fail 'Boot operations require an offline mount'
  if [[ $managed == true ]]; then
    [[ -z $1 ]] || fail 'The session provides the boot partition'
    jq -er '"/dev/disk/by-partuuid/" + (.efi // .firmware).partuuid' "$top/@nix/var/hkk-restore/host.json"
  else
    [[ -n $1 ]] || fail 'Expected boot partition by PARTUUID'
    printf '%s\n' "$1"
  fi
}

repair_generation() {
  local link
  if [[ $# == 0 ]]; then
    link=$(readlink "$profiles/system") || fail 'Profile unavailable: specify --generation N'
    [[ $link =~ ^(/nix/var/nix/profiles/)?system-([1-9][0-9]*)-link$ ]] || fail 'Invalid profile'
    generation=${BASH_REMATCH[2]}
  elif [[ $# == 2 && $1 == --generation && $2 =~ ^[1-9][0-9]*$ ]]; then
    generation=$2
  else
    fail 'Expected repair-boot [--generation N]'
  fi
  system=$(readlink "$profiles/system-$generation-link") || fail "No such generation: $generation"
}

# Reuse an existing generation or allocate a fresh number for an archived closure.
select_generation() {
  local file number max=0 target=$1
  [[ -z ${generation:-} ]] || return 0
  for file in "$profiles"/system-*-link; do
    [[ ${file##*/} =~ ^system-([1-9][0-9]{0,8})-link$ ]] || continue
    number=${BASH_REMATCH[1]}
    if (( number > max )); then max=$number; fi
    if [[ -L $file && $(readlink "$file") == "$target" ]] && (( number > ${generation:-0} )); then
      generation=$number
    fi
  done
  generation=${generation:-$((max + 1))}
}

# Read the installer path from the NixOS wrapper without evaluating shell code.
validate_boot_target() {
  local target=$1 esp=$2 uuid dev entry wrapper installer hook plan expected
  local root_part source spec protected=false arch
  [[ $generation =~ ^[1-9][0-9]{0,8}$ ]] || fail 'Invalid generation number'
  [[ -d $profiles && $(realpath -e -- "$profiles") == "$profiles" ]] || fail 'Unsafe profiles directory'
  if [[ -e $profiles/system-$generation-link || -L $profiles/system-$generation-link ]]; then
    [[ $(readlink "$profiles/system-$generation-link") == "$target" ]] || fail 'Generation changed'
  elif [[ $mode == repair-boot ]]; then
    fail 'Requested generation no longer exists'
  fi
  if [[ $mode != repair-boot && -e $profiles/system && ! -L $profiles/system ]]; then
    fail 'Refusing to overwrite a non-symlink profile'
  fi
  uuid=${esp#/dev/disk/by-partuuid/}
  [[ $esp == /dev/disk/by-partuuid/* ]] || fail 'Expected boot partition by PARTUUID'
  valid_id "$uuid" || fail 'Invalid boot PARTUUID'
  dev=$(partition_path "$uuid") || fail 'Boot partition missing or ambiguous'
  [[ $(blkid -p -s TYPE -o value "$dev") == vfat ]] || fail 'Expected a VFAT boot partition'
  if findmnt -rn -S "$dev" >/dev/null; then fail 'Boot partition already mounted'; fi
  [[ $(blockdev --getro "$dev") == 0 ]] || fail 'Boot device is read-only'

  validate_closure "$target"
  if [[ $mode == system || $mode == combined ]]; then
    require_restore_protocol "$target"
  fi
  for entry in kernel initrd; do
    store_file "$target/$entry" >/dev/null || fail "Target $entry unavailable"
  done
  spec=$(store_file "$target/boot.json") || fail 'Missing bootspec'
  arch=$(jq -ers --arg target "$target" 'select(length == 1) | .[0]["org.nixos.bootspec.v1"] |
    select(.toplevel==$target and .init==($target+"/init")) | .system' "$spec") ||
    fail 'Bootspec does not describe the selected system'
  store_executable "$target/init" || fail 'Missing init'
  source=$(findmnt -rn -v -M "$top" -o SOURCE)
  case "$arch:$(blkid -p -s PART_ENTRY_TYPE -o value "$dev")" in
    "aarch64-linux:$pi_type")
      boot_backend=pi
      boot_description='Raspberry Pi'
      validate_pi_target "$target" "$uuid" "$source"
      return;;
    "x86_64-linux:$efi_type") boot_backend=efi;;
    *) fail 'Bootspec architecture and boot partition type do not match';;
  esac
  for plan in "$top/@nix/var/hkk-restore/host.json" "$top/@nix/store/${target##*/}/hkk-restore/host.json"; do
    [[ -e $plan || -L $plan ]] || continue
    [[ -f $plan && $(realpath -e -- "$plan") == "$plan" ]] || fail 'Invalid EFI plan path'
    case $(jq -er 'if has("secureBootLuks") then (.secureBootLuks | booleans) else false end | tostring' "$plan") in
      true) protected=true;;
      false) ;;
      *) fail 'Invalid Secure Boot key policy';;
    esac
    expected=$(jq -er '.efi.partuuid' "$plan") || fail 'Invalid EFI plan'
    root_part=$(jq -er '.root.partuuid' "$plan") || fail 'Invalid root plan'
    valid_id "$root_part" || fail 'Invalid root PARTUUID'
    lsblk -snr -o PARTUUID "$source" | grep -Fx "$root_part" >/dev/null ||
      fail 'Root device does not match the host plan'
    [[ $expected == "$uuid" ]] || fail 'EFI partition does not match the host plan'
  done

  wrapper=$(store_file "$target/bin/switch-to-configuration")
  installer=$(grep -E '^export INSTALL_BOOTLOADER=' "$wrapper" |
    grep -Eo '/nix/store/[0-9a-z]{32}-[a-zA-Z0-9+._/-]+') || fail 'Boot installer not declared'
  store_executable "$installer" || fail 'Boot installer is missing or not executable'
  [[ $installer == */bin/lzbt ]] || fail 'Expected Lanzaboote'

  hook=$(store_file "$installer")
  if ! grep -Fq -- '--private-key=/nix/var/secrets/secureboot/keys/db/db.key' "$hook" ||
     ! grep -Fq -- '--public-key=/nix/var/secrets/secureboot/keys/db/db.pem' "$hook"; then
    fail 'Unsupported Lanzaboote key paths'
  fi
  # Extract paths only. The activation hook may also run systemd-pcrlock.
  lzbt=$(grep -Eo '^/nix/store/[0-9a-z]{32}-[a-zA-Z0-9+._-]+/bin/lzbt' "$hook") ||
    fail 'Missing Lanzaboote executable'
  boot_systemd=$(grep -Eo -- '--systemd /nix/store/[^ ]+' "$hook") || fail 'Missing systemd path'
  boot_systemd=${boot_systemd#* }
  loader_config=$(grep -Eo -- '--systemd-boot-loader-config /nix/store/[^ ]+' "$hook") ||
    fail 'Missing loader configuration'
  loader_config=${loader_config#* }
  store_executable "$lzbt" || fail 'Invalid Lanzaboote executable'
  store_file "$boot_systemd/lib/systemd/boot/efi/systemd-bootx64.efi" >/dev/null || fail 'Missing systemd-boot'
  store_file "$loader_config" >/dev/null || fail 'Invalid loader configuration'
  stage=$(mktemp -d /run/hkk-boot.XXXXXXXX)
  trap cleanup_boot EXIT
  mkdir "$stage"/{store,image,esp,keys}
  open_signing_keys "$protected"
  printf 'Boot files, installer and EFI checked.\n'
}

# Keys inside secureboot.luks are rooted at db/, not at secureboot/keys/db/.
# Never fall back to the original files hidden beneath the host's mountpoint.
open_signing_keys() {
  local required=$1 uuid entry key_pub cert_pub mapper_name
  if [[ $required == true || -n $signing_uuid || -e $signing_image || -L $signing_image ]]; then
    [[ -f $signing_image && $(realpath -e -- "$signing_image") == "$signing_image" ]] ||
      fail 'Missing or unsafe secureboot.luks'
    cryptsetup isLuks --type luks2 "$signing_image" || fail 'Invalid secureboot.luks'
    uuid=$(cryptsetup luksUUID "$signing_image")
    valid_id "$uuid" || fail 'Invalid Secure Boot LUKS UUID'
    [[ -z $signing_uuid || $signing_uuid == "$uuid" ]] || fail 'Secure Boot container changed since restore'
    signing_uuid=$uuid
    [[ -t 0 ]] || fail 'A terminal is required for the secureboot.luks recovery password'
    mapper_name="hkk-signing-${stage##*.}"
    [[ ! -e /dev/mapper/$mapper_name ]] || fail 'Signing mapper already exists'
    printf 'Enter the LUKS recovery password for secureboot.luks.\n' >&2
    cryptsetup open --type luks2 --readonly --disable-external-tokens "$signing_image" "$mapper_name" ||
      fail 'Cannot unlock secureboot.luks'
    signing_mapper=$mapper_name
    mount -t ext4 -o ro,noload,nodev,nosuid,noexec "/dev/mapper/$signing_mapper" "$stage/keys"
    keys=$stage/keys/db
  else
    printf 'Using legacy Secure Boot key files (no secureboot.luks).\n'
    keys=$top/@nix/var/secrets/secureboot/keys/db
  fi
  for entry in db.key db.pem; do
    [[ -f $keys/$entry && $(realpath -e -- "$keys/$entry") == "$keys/$entry" ]] ||
      fail "Missing Secure Boot file: $entry"
  done
  key_pub=$(openssl pkey -in "$keys/db.key" -passin pass: -pubout) || fail 'Invalid signing key'
  cert_pub=$(openssl x509 -in "$keys/db.pem" -pubkey -noout) || fail 'Invalid signing certificate'
  [[ -n $key_pub && $key_pub == "$cert_pub" ]] || fail 'Secure Boot key and certificate do not match'
}

close_signing_keys() {
  [[ -n $signing_mapper ]] || return 0
  if mountpoint -q "$stage/keys"; then umount "$stage/keys" || return 1; fi
  cryptsetup close "$signing_mapper" || return 1
  signing_mapper=
}

cleanup_boot() {
  local dir
  close_signing_keys || return 1
  for dir in "$stage/esp" "$stage/store"; do
    if mountpoint -q "$dir"; then umount "$dir" || return 1; fi
  done
  rm -rf --one-file-system -- "$stage"
}

# Build just this generation on a temporary ESP. Lanzaboote may garbage
# collect its output, so never give it direct access to the actual ESP.
prepare_boot() {
  if [[ $boot_backend == pi ]]; then prepare_pi_boot "$1" "$2" "$4"; return; fi
  local target=$1 esp=$2 number=$3 file rel available needed=0
  local -a entries
  mount --bind "$top/@nix/store" "$stage/store"
  mount -o remount,bind,ro,exec,nodev,nosuid "$stage/store"
  if ! bwrap --unshare-all --die-with-parent --clearenv --cap-drop ALL \
    --ro-bind "$stage/store" /nix/store --proc /proc --dev /dev --tmpfs /tmp \
    --ro-bind "$keys/db.key" /keys/db.key --ro-bind "$keys/db.pem" /keys/db.pem \
    --symlink "$target" "/profiles/system-$number-link" --bind "$stage/image" /boot \
    --chdir / -- "$lzbt" install --system x86_64-linux --systemd "$boot_systemd" \
    --systemd-boot-loader-config "$loader_config" --allow-unsigned false \
    --private-key /keys/db.key --public-key /keys/db.pem /boot "/profiles/system-$number-link" \
    > "$stage/installer.log" 2>&1; then
    cat "$stage/installer.log" >&2
    fail 'Cannot prepare signed boot files'
  fi
  umount "$stage/store"

  local image=$stage/image
  entries=("$image/EFI/Linux/nixos-generation-$number-"*.efi)
  [[ ${#entries[@]} == 1 && ${entries[0]} != *-specialisation-* ]] ||
    fail 'Expected exactly one boot entry without specialisations'
  for rel in EFI EFI/nixos EFI/Linux EFI/systemd EFI/BOOT loader; do
    [[ -d $image/$rel && ! -L $image/$rel ]] || fail 'Unsafe output directory'
  done
  local -a kernels=("$image"/EFI/nixos/kernel-*.efi) initrds=("$image"/EFI/nixos/initrd-*.efi)
  [[ ${#kernels[@]} == 1 && ${#initrds[@]} == 1 ]] || fail 'Incomplete kernel or initrd output'
  boot_files=("${kernels[0]}" "${initrds[0]}" "${entries[0]}" "$image/EFI/systemd/systemd-bootx64.efi" "$image/EFI/BOOT/BOOTX64.EFI")
  for file in "${boot_files[@]}" "$image/loader/loader.conf"; do
    [[ -f $file && ! -L $file && -s $file ]] || fail "Invalid boot file: $file"
  done
  for file in "${entries[0]}" "$image/EFI/systemd/systemd-bootx64.efi" "$image/EFI/BOOT/BOOTX64.EFI"; do
    sbverify --cert "$keys/db.pem" "$file" >/dev/null || fail "Invalid EFI signature: $file"
  done
  close_signing_keys
  # The selected generation may be older than other entries on the ESP.
  grep -Ev '^[[:space:]]*default[[:space:]]' "$image/loader/loader.conf" > "$stage/loader.conf" ||
    [[ $? == 1 ]] || fail 'Cannot prepare loader.conf'
  printf 'default %s\n' "${entries[0]##*/}" >> "$stage/loader.conf"
  mv -T "$stage/loader.conf" "$image/loader/loader.conf"
  boot_files+=("$image/loader/loader.conf")

  mount -t vfat -o umask=0077,nodev,nosuid,noexec "$esp" "$stage/esp"
  [[ $(findmnt -rn -M "$stage/esp" -o OPTIONS) == rw,* ]] || fail 'EFI filesystem is read-only'
  for rel in EFI EFI/nixos EFI/Linux EFI/systemd EFI/BOOT loader; do
    [[ ! -e $stage/esp/$rel || -d $stage/esp/$rel ]] || fail "Unexpected file on ESP: $rel"
  done
  for file in "${boot_files[@]}"; do
    rel=${file#"$image/"}
    [[ ! -d $stage/esp/$rel ]] || fail "Unexpected directory on ESP: $rel"
    if ! cmp -s "$file" "$stage/esp/$rel"; then
      needed=$((needed + $(stat -c %s "$file") + 65536))
    fi
  done
  available=$(df -B1 --output=avail "$stage/esp" | tail -1)
  (( available >= needed )) || fail 'Insufficient space on EFI partition'
}

publish_boot() {
  local mode=$1 target=$2 number=$3 rid=$4 link tmp
  link=system-$number-link
  if [[ $mode != repair-boot && ! -L $profiles/$link ]]; then
    ln -sT -- "$target" "$profiles/$link"
    sync -f "$profiles"
  fi
  [[ $(readlink "$profiles/$link") == "$target" ]] || fail 'Generation link changed'

  if [[ $boot_backend == pi ]]; then
    publish_pi_boot "$rid"
  else
    publish_efi_boot "$rid"
  fi
  if [[ $mode != repair-boot ]]; then
    tmp=$profiles/.hkk-$rid
    ln -sfnT -- "$link" "$tmp"
    mv -fT -- "$tmp" "$profiles/system"
    sync -f "$profiles"
  fi
  printf 'Installed %s boot files for generation %s.\n' "$boot_description" "$number"
}

# Publish payloads first and loader.conf last, keeping unrelated entries.
publish_efi_boot() {
  local rid=$1 file dest tmp
  for file in "${boot_files[@]}"; do
    dest=$stage/esp/${file#"$stage/image/"}
    if cmp -s "$file" "$dest"; then continue; fi
    mkdir -p -- "${dest%/*}"
    tmp=${dest%/*}/.hkk-$rid.tmp
    cp -T -- "$file" "$tmp"
    sync -f "$tmp"
    mv -fT -- "$tmp" "$dest"
    sync -f "$dest"
    cmp -s "$file" "$dest" || fail "Failed to verify $dest"
  done
}
