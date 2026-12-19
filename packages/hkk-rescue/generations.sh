# The encrypted records and profiles are authoritative. Never select a
# generation for deletion based only on the contents of the writable ESP.
record_number() {
  local record=$state/$1.json
  [[ -f $record && ! -L $record ]] || fail "Invalid $1 record"
  jq -ser --arg fs "$fs_uuid" --arg esp "$esp_id" '
    select(length == 1) | .[0] |
    select(.filesystem == $fs and .esp == $esp and
      (.generation | type == "number" and (tostring | test("^[1-9][0-9]{0,8}$")))) |
    .generation' "$record"
}

# Lanzaboote thin stubs store paths relative to the ESP in these sections.
# Only allow one basename in EFI/nixos, even on a malformed ESP.
payload_name() {
  local file=$1 section=$2 kind=$3 ref prefix="\\EFI\\nixos\\"
  ref=$(objcopy -O binary -j "$section" "$file" /dev/stdout)
  [[ $ref == "$prefix"* ]] || fail "Invalid $section path in $file"
  ref=${ref#"$prefix"}
  [[ $ref =~ ^$kind-[a-zA-Z0-9._+-]+\.efi$ ]] || fail "Unsafe $section path in $file"
  printf '%s\n' "$ref"
}

# These helpers share the local inventory of manage_generations.
scan_boot_entries() {
  local file name id cmdline kernel initrd payload
  local -A retained=() obsolete=()
  for file in "$stage/esp/EFI/Linux/"*.[Ee][Ff][Ii]; do
    name=${file##*/}
    [[ -s $file && -f $file && ! -L $file &&
       $name =~ ^nixos-generation-([1-9][0-9]{0,8})-[a-zA-Z0-9._-]+\.efi$ ]] ||
      fail "Unexpected Rescue EFI entry: $name"
    id=${BASH_REMATCH[1]}
    [[ -z ${entries_by_id[id]:-} && ( -n ${systems[id]:-} || -n ${remove[id]:-} ) ]] ||
      fail "Ambiguous or unmanaged Rescue EFI entry: $name"
    entries_by_id[id]=$name
    sbverify --cert "$keys/db.pem" "$file" >/dev/null || fail "Cannot authenticate $name"
    cmdline=$(objcopy -O binary -j .cmdline "$file" /dev/stdout)
    [[ -z ${systems[id]:-} || ${cmdline%% *} == "init=${systems[id]}/init" ]] ||
      fail "Rescue profile and EFI entry disagree for generation $id"
    kernel=$(payload_name "$file" .linux kernel)
    initrd=$(payload_name "$file" .initrd initrd)
    for payload in "$kernel" "$initrd"; do
      if [[ -n ${remove[id]:-} ]]; then
        obsolete[${payload,,}]=$payload
      else
        [[ -s $stage/esp/EFI/nixos/$payload ]] || fail "Missing Rescue payload: $payload"
        retained[${payload,,}]=1
      fi
    done
  done
  for id in "${!systems[@]}"; do
    [[ -n ${entries_by_id[id]:-} || ( $resuming == true && -n ${remove[id]:-} ) ]] ||
      fail "Missing EFI entry for generation $id"
    [[ -n ${remove[id]:-} || -f $stage/target${systems[id]}/init ]] ||
      fail "Missing Rescue init for generation $id"
  done
  for payload in "${!obsolete[@]}"; do
    [[ -z ${retained[$payload]:-} ]] || continue
    unused+=("${obsolete[$payload]}")
  done
}

apply_cleanup() {
  local tmp id payload roots store="local?root=$stage/target"
  # Check the offline store's own GC roots before detaching anything.
  roots=$(nix-store --store "$store" --gc --print-roots)
  for id in "${!systems[@]}"; do
    [[ -n ${remove[id]:-} || $roots == *" -> ${systems[id]}"* ]] ||
      fail "Missing Rescue GC root for generation $id"
  done
  if [[ $resuming == false ]]; then
    tmp=$(mktemp "$state/.cleanup.XXXXXXXX")
    jq -n --arg fs "$fs_uuid" --arg esp "$esp_id" --args \
      '{filesystem:$fs, esp:$esp, generations:$ARGS.positional}' "${!remove[@]}" > "$tmp"
    mv -T "$tmp" "$journal"
    sync -f "$state"
  fi
  # The journal lets a retry reconstruct every unfinished removal. Delete
  # the selected stubs only after their unshared payloads have been removed.
  for payload in "${unused[@]}"; do
    rm -f -- "$stage/esp/EFI/nixos/$payload"
  done
  for id in "${!remove[@]}"; do
    if [[ -n ${entries_by_id[id]:-} ]]; then
      rm -- "$stage/esp/EFI/Linux/${entries_by_id[id]}"
    fi
  done
  sync -f "$stage/esp"
  for id in "${!remove[@]}"; do
    rm -f -- "$profiles/system-$id-link"
  done
  sync -f "$profiles"
  nix-store --store "$store" --gc
  sync -f "$profiles"
  rm -- "$journal"
  sync -f "$state"
  printf 'Rescue cleanup complete.\n'
}

manage_generations() {
  local selected=$1 current='' verified='' pending='' journal=$state/cleanup.json
  local resuming=false id file label role ordered remaining=$keep
  local -a systems=() remove=() entries_by_id=() unused=()
  for role in current verified pending; do
    file=$state/$role.json
    [[ -e $file || -L $file ]] || continue
    id=$(record_number "$role") || fail "Invalid Rescue $role record"
    case $role in
      current) current=$id ;;
      verified) verified=$id ;;
      pending) pending=$id ;;
    esac
  done
  [[ -n $current || -n $pending ]] || fail 'No managed Rescue installation'
  for file in "$profiles"/system-*-link; do
    [[ -e $file || -L $file ]] || continue
    [[ -L $file && ${file##*/} =~ ^system-([1-9][0-9]{0,8})-link$ ]] ||
      fail "Invalid Rescue profile: $file"
    id=${BASH_REMATCH[1]}
    systems[id]=$(readlink "$file")
    [[ ${systems[id]} =~ ^/nix/store/[a-z0-9]{32}-nixos-system-hkk-rescue-[a-zA-Z0-9._+-]+$ ]] ||
      fail "Invalid Rescue store path for generation $id"
  done
  ordered=$(printf '%s\n' "${!systems[@]}" | sort -rn)
  if [[ $action == generations ]]; then
    printf '%-12s %-22s %s\n' GENERATION STATUS SYSTEM
    for id in $ordered; do
      label=
      if [[ $id == "$current" ]]; then label=current; fi
      if [[ $id == "$verified" ]]; then label=${label:+$label,}verified; fi
      if [[ $id == "$pending" ]]; then label=${label:+$label,}pending; fi
      printf '%-12s %-22s %s\n' "$id" "${label:-older}" "${systems[id]}"
    done
    if [[ -n $pending && -z ${systems[pending]:-} ]]; then
      printf '%-12s %-22s %s\n' "$pending" pending '(profile not published)'
    fi
    if [[ -e $journal ]]; then printf 'Cleanup interrupted. Run hkk-rescue cleanup.\n'; fi
    return 0
  fi

  [[ -z $pending ]] || fail 'Finish the pending Rescue deployment before cleanup'
  [[ $(readlink "$profiles/system") == "system-$current-link" ]] ||
    fail 'Rescue profile does not match the current generation'
  if [[ -e $journal || -L $journal ]]; then
    [[ -f $journal && ! -L $journal && -z $selected ]] ||
      fail 'Resume interrupted cleanup with hkk-rescue cleanup'
    ordered=$(jq -ser --arg fs "$fs_uuid" --arg esp "$esp_id" '
      select(length == 1) | .[0] | select(.filesystem == $fs and .esp == $esp) |
      .generations | select(type == "array" and length > 0 and
        all(.[]; type == "string" and test("^[1-9][0-9]{0,8}$"))) | .[]' "$journal") ||
      fail 'Invalid Rescue cleanup journal'
    resuming=true
    printf 'Resuming Rescue cleanup.\n'
  elif [[ -n $selected ]]; then
    [[ -n ${systems[selected]:-} ]] || fail "Unknown Rescue generation: $selected"
    ordered=$selected
  elif [[ $action == update ]]; then
    # The incoming generation occupies one retention slot.
    remaining=$((keep - 1))
  fi
  for id in $ordered; do
    if [[ $resuming == false && -z $selected && $remaining -gt 0 ]]; then
      remaining=$((remaining - 1))
      continue
    fi
    if [[ $id == "$current" || $id == "$verified" ]]; then
      [[ -z $selected && $resuming == false ]] || fail "Protected Rescue generation: $id"
      continue
    fi
    remove[id]=1
  done
  if (( ${#remove[@]} == 0 )); then
    printf 'No Rescue generations to remove.\n'
    return 0
  fi
  scan_boot_entries
  for role in current verified; do
    file=$state/$role.json
    [[ -f $file ]] || continue
    id=$(record_number "$role")
    [[ -n ${systems[id]:-} && -f $stage/target${systems[id]}/init &&
       $(jq -er .system "$file") == "${systems[id]}" &&
       $(jq -er .entry "$file") == "${entries_by_id[id]}" ]] ||
      fail "Inconsistent $role Rescue generation"
  done
  [[ $(grep -E '^[[:space:]]*default[[:space:]]' "$stage/esp/loader/loader.conf") == "default ${entries_by_id[current]}" ]] ||
    fail 'Rescue loader default does not match the current generation'
  if [[ $dry_run == true ]]; then printf 'Cleanup preview only. No changes will be made.\n'; fi
  printf 'Remove Rescue generation %s (profile and EFI entry).\n' "${!remove[@]}"
  if (( ${#unused[@]} )); then printf 'Remove unused EFI payload: %s\n' "${unused[@]}"; fi
  printf 'Collect unreferenced paths in the Rescue Nix store.\n'
  if [[ $dry_run == false ]]; then apply_cleanup; fi
}
