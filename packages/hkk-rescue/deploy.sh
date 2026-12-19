publish_summary() (
  # The desktop needs only the installation time and the plan fingerprint.
  # Keep both outside the private key directory and the encrypted Rescue disk.
  local dir=/nix/var/hkk-rescue fingerprint=$stage/target$1/hkk-rescue-plan.sha256
  local hash='' tmp
  [[ $dry_run == false ]] || return 0
  if [[ -f $fingerprint && ! -L $fingerprint ]]; then
    hash=$(<"$fingerprint")
    [[ $hash =~ ^[0-9a-f]{64}$ ]] || fail 'Invalid Rescue plan fingerprint'
  fi
  [[ ! -L $dir && ( ! -e $dir || ( -d $dir && -O $dir ) ) ]] ||
    fail 'Unsafe Rescue summary directory'
  install -d -m0755 "$dir"
  tmp=$(mktemp "$dir/.installed.XXXXXXXX")
  trap 'rm -f -- "$tmp"' EXIT
  jq -e --arg hash "$hash" '
    select(.installedAt | type == "number" and . > 0) |
    {installedAt, planHash: (if $hash == "" then null else $hash end)}
  ' "$state/current.json" > "$tmp"
  chmod 0644 "$tmp"
  mv -Tf "$tmp" "$dir/installed.json"
  sync -f "$dir"
)

mark_installed() {
  local marker=$key_image.installed
  if [[ $dry_run == true ]]; then
    printf 'Would restore the missing installation marker: %s\n' "$marker"
    return
  fi
  # The marker lives on the PC. Never follow a link or truncate an existing file.
  (set -C; : > "$marker") || fail "Could not create $marker. Retry hkk-rescue install."
  sync -f "$marker"
}

# Before pending.json is published, a crash can leave only the state
# directories and private mktemp files. Never adopt any other contents.
check_initial_layout() (
  local dir path
  shopt -s dotglob nullglob
  for dir in "$stage/top"/{@root,@nix,@var_log} "$stage/esp"; do
    [[ -d $dir && ! -L $dir ]] || fail "Invalid Rescue directory: $dir"
    for path in "$dir"/*; do
      [[ $path == "$stage/top/@nix/var" && -d $path && ! -L $path && -O $path ]] ||
        fail "Rescue installation requires an empty ${dir#"$stage/"}"
    done
  done
  for path in "$stage/top/@nix/var"/*; do
    [[ $path == "$stage/top/@nix/var/hkk-rescue" && -d $path && ! -L $path && -O $path ]] ||
      fail "Unexpected Rescue data: $path"
  done
  for path in "$stage/top/@nix/var/hkk-rescue"/*; do
    [[ ${path##*/} =~ ^\.pending\.[a-zA-Z0-9]{8}$ && -f $path && ! -L $path && -O $path &&
       $(stat -c '%a:%h' "$path") == 600:1 ]] || fail "Unexpected Rescue data: $path"
  done
)

check_generation() {
  local record=$state/current.json pending=$state/pending.json dir old system installed
  for dir in "$record" "$pending" "$state/verified.json"; do
    [[ ! -L $dir && ( ! -e $dir || -f $dir ) ]] || fail "Invalid Rescue record: $dir"
  done
  if [[ -f $pending ]]; then
    jq -e --arg op "$action" --arg system "$target" --arg fs "$fs_uuid" --arg esp "$esp_id" '
      .action == $op and .system == $system and .filesystem == $fs and .esp == $esp
    ' "$pending" >/dev/null || fail 'Resume the original Rescue deployment with its original PC generation'
    generation=$(jq -er .generation "$pending")
    printf 'Resuming generation %s.\n' "$generation"
  elif [[ $action == install && ! -f $record ]]; then
    check_initial_layout || return 1
    generation=1
  else
    [[ -s $record ]] || fail 'No managed Rescue installation. Run install first.'
    jq -e --arg fs "$fs_uuid" --arg esp "$esp_id" '
      .filesystem == $fs and .esp == $esp and (.generation | type == "number") and
      (.entry | test("^nixos-generation-[1-9][0-9]*-[A-Za-z0-9._-]+\\.efi$"))
    ' "$record" >/dev/null || fail 'Rescue installation does not match the target'
    old=$(jq -er .generation "$record")
    system=$(jq -er .system "$record")
    installed=$(jq -er .entry "$record")
    [[ $old =~ ^[1-9][0-9]{0,8}$ &&
       $system =~ ^/nix/store/[a-z0-9]{32}-nixos-system-hkk-rescue-[a-zA-Z0-9._+-]+$ &&
       $(readlink "$profiles/system") == "system-$old-link" &&
       $(readlink "$profiles/system-$old-link") == "$system" &&
       -s $stage/esp/EFI/Linux/$installed ]] ||
      fail 'Rescue profile or EFI generation is inconsistent'
    if [[ $action == install ]]; then
      # The Intel commit may have survived a crash before the PC marker did.
      # Never turn an automatic install into an update, even after a PC rebuild.
      [[ -n $boot_id && $installed == nixos-generation-"$old"-*.efi &&
         -f $stage/target$system/init && -s $stage/esp/EFI/systemd/systemd-bootx64.efi &&
         $(grep -E '^[[:space:]]*default[[:space:]]' "$stage/esp/loader/loader.conf") == "default $installed" ]] ||
        fail 'Cannot confirm the existing Rescue installation'
      publish_summary "$system"
      mark_installed
      printf 'Rescue generation %s is already installed.\n' "$old"
      exit 0
    fi
    if [[ $system == "$target" ]]; then
      publish_summary "$system"
      printf 'Rescue generation %s is already installed.\n' "$old"
      exit 0
    fi
    generation=$((old + 1))
  fi
  [[ $generation =~ ^[1-9][0-9]{0,8}$ ]] || fail 'Invalid Rescue generation number'
  link=system-$generation-link
  if [[ -L $profiles/$link || -e $profiles/$link ]]; then
    [[ -f $pending && $(readlink "$profiles/$link") == "$target" ]] ||
      fail 'Refusing to overwrite an existing Rescue generation'
  fi
}

check_space() {
  local available required path size closure
  # Only count store paths that need copying. The final copy and integrity
  # check are authoritative, especially with compression and shared extents.
  closure=$(nix --extra-experimental-features nix-command path-info -r --json --json-format 1 "$target" |
    jq -er 'to_entries[] | [.key, .value.narSize] | @tsv')
  required=0
  while IFS=$'\t' read -r path size; do
    [[ $path == /nix/store/* && $size =~ ^[0-9]+$ ]] || fail 'Invalid Nix closure'
    if [[ ! -e $stage/target$path && ! -L $stage/target$path ]]; then
      required=$((required + size))
    fi
  done <<< "$closure"
  available=$(df -B1 --output=avail "$stage/top" | tail -1)
  printf 'Store estimate: %s bytes, available: %s bytes.\n' "$required" "$available"
  (( available > required )) || fail 'Insufficient space on Rescue Btrfs'
}

copy_system() {
  local store="local?root=$stage/target" marker=$stage/top/@root/etc/NIXOS
  local -a cli=(nix --extra-experimental-features nix-command)
  # Only copy the system pinned by Nix. Locally built store objects need not
  # have binary cache signatures. Never execute target activation on the PC.
  "${cli[@]}" copy --no-check-sigs --to "$store" "$target"
  "${cli[@]}" store verify --store "$store" --recursive --no-trust "$target"
  [[ -f $stage/target$target/init ]] ||
    fail 'Missing Rescue init in the target store'
  mkdir -p "$profiles"
  if [[ ! -d $stage/top/@root/etc ]]; then mkdir -m0755 "$stage/top/@root/etc"; fi
  if [[ $action == install && ! -e $marker ]]; then
    [[ ! -L $marker ]] || fail 'Unsafe NIXOS marker'
    touch "$marker"
  fi
  if [[ ! -L $profiles/$link ]]; then ln -sT "$target" "$profiles/$link"; fi
  sync -f "$profiles"
}

publish_generation() {
  local file tmp
  mkdir -p "$state"
  chmod 0700 "$state"
  if [[ ! -f $state/pending.json ]]; then
    tmp=$(mktemp "$state/.pending.XXXXXXXX")
    jq -n --arg system "$target" --arg fs "$fs_uuid" --arg esp "$esp_id" \
      --arg op "$action" --arg entry "$entry" --argjson number "$generation" \
      '{system:$system, filesystem:$fs, esp:$esp, action:$op, generation:$number, entry:$entry}' > "$tmp"
    mv -T "$tmp" "$state/pending.json"
    sync -f "$state"
  fi
  copy_system
  for file in "${boot_files[@]}"; do publish_file "$file"; done
  register_rescue

  # Keep all old profiles, kernels, initrds and signed entries. Only the two
  # selectors change, after the new system and its EFI payload are durable.
  ln -sfnT "$link" "$profiles/.hkk-rescue-next"
  mv -Tf "$profiles/.hkk-rescue-next" "$profiles/system"
  sync -f "$profiles"
  publish_file "$stage/image/loader/loader.conf"
  tmp=$(mktemp "$state/.current.XXXXXXXX")
  jq '. + {installedAt: now | floor}' "$state/pending.json" > "$tmp"
  mv -Tf "$tmp" "$state/current.json"
  sync -f "$state"
  rm -- "$state/pending.json"
  sync -f "$state"
  publish_summary "$target"
  if [[ $action == install ]]; then mark_installed; fi
  printf 'Installed Rescue generation %s. Boot verification pending.\n' "$generation"
}

prepare_rescue() {
  exec 8>>/run/lock/hkk-disk-init.lock
  flock -n 8 || fail 'Disk key maintenance in progress'

  stage=$(mktemp -d /run/hkk-rescue.XXXXXXXX)
  key_mapper=hkk-rescue-keys-${stage##*.}
  keys_open=false
  root_open=false
  trap cleanup_deployment EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  mkdir -p "$stage"/{image,esp,key,top,target/nix}
  mount_rescue
}

deploy() {
  if [[ $action == install && ( -e $key_image.installed || -L $key_image.installed ) ]]; then
    fail "Rescue installation marker already exists: $key_image.installed"
  fi
  [[ $target == /nix/store/*-nixos-system-hkk-rescue-* && -x $target/init ]] ||
    fail 'Invalid pinned Rescue system'
  jq -e --arg target "$target" '."org.nixos.bootspec.v1" |
    .toplevel == $target and .init == ($target + "/init") and .initrdSecrets == null' \
    "$target/boot.json" >/dev/null || fail 'Invalid Rescue boot specification or unexpected initrd secrets'
  read_firmware optional
  [[ $boot_order =~ ^[[:xdigit:]]{4}(,[[:xdigit:]]{4})*$ ]] || fail 'Cannot preserve BootOrder'
  [[ ! -e $state/cleanup.json && ! -L $state/cleanup.json ]] ||
    fail 'Finish the interrupted cleanup with hkk-rescue cleanup first'
  check_generation
  printf 'Rescue %s: generation %s, %s\n' "$action" "$generation" "$target"
  stage_boot
  if [[ -f $state/pending.json ]]; then
    [[ $(jq -er .entry "$state/pending.json") == "$entry" ]] ||
      fail 'Signing identity or boot entry changed during interrupted deployment'
  elif [[ $action == update && $auto_cleanup == true ]]; then
    manage_generations ""
  fi
  check_space
  check_esp_space
  if [[ $dry_run == true ]]; then
    printf 'Preflight complete. No changes to Rescue or firmware.\n'
    return
  fi
  publish_generation
}
