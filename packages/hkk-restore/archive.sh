# Pre-verification records are eligible for offline purge only.
archive_volumes() {
  local source=$1 action=$2 file fs
  valid_id "$source" || fail 'Invalid restore ID'
  file=$archive/$source.json
  [[ -f $file && ! -L $file ]] || fail 'Unknown restore ID'
  fs=$(findmnt -rn -M "$top" -o UUID)
  valid_id "$fs" || fail 'Cannot identify Btrfs filesystem'
  jq -ecs --arg action "$action" --arg online "$online" --arg id "$source" --arg fs "$fs" '
    def subid: type == "string" and test("^[1-9][0-9]*$");
    select(length == 1) | .[0] |
    def uuid: type == "string" and test("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$");
    def verified: .restore_version == 1 and .filesystem_uuid == $fs and
      (.prepared_boot_id | uuid) and (.verified_boot_id | uuid) and .verified_boot_id != .prepared_boot_id;
    def legacy: $action=="purge" and $online=="false" and
      (has("restore_version") or has("filesystem_uuid") or has("verified_boot_id") or has("prepared_boot_id") | not);
    select(.restore_id == $id and .status == "complete" and (verified or legacy) and
      (.archive_status == null or .archive_status == "stored" or
       ($action=="purge" and (.archive_status=="purging" or .archive_status=="purged"))) and
      (.volumes | keys) == ({
        root:["root"],home:["home"],both:["home","root"],
        system:["root"],combined:["home","root"]
      }[.mode]) and
      all(.volumes[]; .done == true and (.original_id | subid) and
        (.new_id | subid) and .new_id != .original_id)) |
    .volumes
  ' "$file" || fail 'Expected a verified snapshot restore on this filesystem'
}

# A completed undo moved its source back into service. Those IDs may later
# appear in another archive. Only the current owner may delete them.
archive_index() {
  local file
  local -a files=()
  for file in "$archive"/*.json; do
    [[ -f $file && ! -L $file ]] || fail 'Unsafe restore history entry'
    files+=("$file")
  done
  jq -sc '
    [.[] | select(.status=="complete")] as $rows |
    INDEX($rows[] | select(.phase=="undo" and .undo_of!=null); .undo_of) as $used |
    {used:($used | keys), owners:
      [$rows[] | select(.archive_status!="purged" and $used[.restore_id]==null) |
        .restore_id as $rid | .volumes[] | {id:.original_id, owner:$rid}]}
  ' "${files[@]}" </dev/null
}

# Check mount roots, including bind mounts, in the visible mount namespaces.
# Btrfs assigns a different st_dev to each subvolume. Use mountinfo's device
# number for the filesystem, then compare the subvolume ID and path.
check_archive_mounts() {
  local dev pattern proc ns info rc
  local -A seen=()
  dev=$(findmnt -rn -M "$top" -o MAJ:MIN)
  [[ $dev =~ ^[0-9]+:[0-9]+$ ]] || fail 'Cannot identify mount device'
  pattern="^[0-9]+ [0-9]+ $dev (/@hkk-old-$rid-(root|home)(/| )|.* - btrfs .*[, ]subvolid=($ids)(,|$))"
  for proc in /proc/self /proc/1 /proc/[0-9]*; do
    [[ -e $proc/ns/mnt ]] || continue
    ns=$(readlink "$proc/ns/mnt") || { [[ ! -d $proc ]] && continue; fail 'Cannot identify mount namespace'; }
    [[ -z ${seen[$ns]:-} ]] || continue
    info=$proc/mountinfo
    if grep -Eq "$pattern" "$info"; then
      fail "Archive is mounted in $info"
    else
      rc=$?
      if [[ $rc != 1 ]]; then
        [[ ! -d $proc ]] && continue
        fail "Cannot inspect $info"
      fi
    fi
    seen[$ns]=1
  done
  [[ ${#seen[@]} -gt 0 ]] || fail 'Cannot inspect mounts'
}

check_candidate() {
  local path=$1 expected=$2
  [[ -d $path && ! -L $path && $(realpath -e -- "$path") == "$path" &&
     $(subid "$path") == "$expected" ]] || fail "Archive identity mismatch: $path"
  [[ $expected != "$default_id" ]] || fail "Default Btrfs subvolume: $path"
  if [[ $path == "$top"/@hkk-old-*/* ]]; then
    local contents
    contents=$(ls -Aq -- "$path")
    [[ -z $contents ]] || fail "Nonempty nested subvolume: $path"
  fi
}

add_candidate() {
  check_candidate "$1" "$2"
  paths+=("$1")
  numbers+=("$2")
  ids=${ids:+$ids|}$2
}

plan_original() {
  local path=$1 expected=$2 children line child number
  check_candidate "$path" "$expected"
  # systemd-tmpfiles creates these even on a fresh NixOS installation.
  # Never recursively delete an arbitrary nested tree.
  children=$(btrfs subvolume list -o "$path")
  if [[ -n $children ]]; then
    while IFS= read -r line; do
      [[ $line =~ ^ID\ ([0-9]+)\ .*\ path\ (.+)$ ]] || fail 'Unknown nested subvolume'
      number=${BASH_REMATCH[1]}
      child=$top/${BASH_REMATCH[2]}
      case $child in
        "$top/@hkk-old-$rid-root/srv"|"$top/@hkk-old-$rid-root/var/lib/machines"|"$top/@hkk-old-$rid-root/var/lib/portables") ;;
        *) fail "Nested subvolume requires manual inspection: $child";;
      esac
      add_candidate "$child" "$number"
    done <<< "$children"
  fi
  add_candidate "$path" "$expected"
}

check_archive_pin() {
  local pin=$gc/$rid previous
  if [[ -L $pin || -e $pin ]]; then
    previous=$(jq -er .previous_profile "$file") || fail 'Unexpected GC root'
    [[ -L $pin && $previous =~ ^/nix/store/[0-9a-z]{32}-[^/]+$ &&
       $(readlink -- "$pin") == "$previous" ]] || fail 'Archive GC root mismatch'
  fi
}

purge_archive() {
  local rid=$1 file=$archive/$1.json volumes status index used default_id c expected path i ids=''
  local -a paths=() numbers=()
  volumes=$(archive_volumes "$rid" purge)
  status=$(jq -r '.archive_status // "stored"' "$file")
  if [[ $status == purged ]]; then
    printf 'Already purged: %s\n' "$rid"
    return 0
  fi
  index=$(archive_index)
  used=$(jq -r --arg id "$rid" '.used | index($id) != null' <<< "$index")
  default_id=$(btrfs subvolume get-default "$top")
  [[ $default_id =~ ^ID\ ([0-9]+)\  ]] || fail 'Cannot identify default subvolume'
  default_id=${BASH_REMATCH[1]}
  check_archive_pin

  for c in root home; do
    expected=$(jq -r --arg c "$c" '.[$c].original_id // empty' <<< "$volumes")
    [[ -n $expected ]] || continue
    path=$top/@hkk-old-$rid-$c
    if [[ ! -e $path && ! -L $path ]]; then
      if [[ $used == true ]]; then continue; fi
      [[ $status == purging ]] || fail "Missing archive: $path"
      local remaining
      remaining=$(btrfs subvolume list "$top")
      if grep -q "^ID $expected " <<< "$remaining"; then fail 'Archive moved during purge'; fi
      continue
    fi
    [[ $used == false ]] || fail 'Unexpected archive after undo'
    jq -e --arg owner "$rid" --arg id "$expected" \
      'all(.owners[]; .id != $id or .owner == $owner)' <<< "$index" >/dev/null ||
      fail 'Subvolume claimed by another restore'
    plan_original "$path" "$expected"
  done
  if [[ -n $ids ]]; then check_archive_mounts; fi

  if [[ $dry_run == true ]]; then
    printf 'Dry run: purge %s. History retained, undo unavailable after purge.\n' "$rid"
    for i in "${!paths[@]}"; do printf '  Remove %s (ID %s)\n' "${paths[$i]##"$top"/}" "${numbers[$i]}"; done
    if [[ -L $gc/$rid ]]; then printf '  Release GC root %s\n' "$gc/$rid"; fi
    return 0
  fi

  # Persist intent before the first deletion. Repeating purge --yes can then
  # finish a partial operation without treating a missing archive as success.
  save_record "$file" '.archive_status="purging" | .undo_available=false' "$file"
  for i in "${!paths[@]}"; do
    check_candidate "${paths[$i]}" "${numbers[$i]}"
    btrfs subvolume delete --commit-after "${paths[$i]}"
  done
  check_archive_pin
  if [[ -L $gc/$rid ]]; then
    rm -- "$gc/$rid"
    sync -f "$gc"
  fi
  save_record "$file" '.archive_status="purged" | .purged_at=(now|todateiso8601)' "$file"
  printf 'Archive purged: %s. History retained.\n' "$rid"
}

# Availability is derived from the current IDs. A later restore can temporarily
# prevent undo even when the archived originals are still present.
archive_summary() {
  local rid=$1 file=$2 status volumes c saved live target possible=yes
  status=$(jq -er '.archive_status // (if .mode=="repair-boot" then "none"
    elif .restore_version==null then "legacy" else "stored" end)' "$file" 2>/dev/null) ||
    { echo 'invalid no'; return; }
  case $status in
    none|legacy|purging|purged) echo "$status no"; return;;
    stored) ;;
    *) echo 'invalid no'; return;;
  esac
  volumes=$(archive_volumes "$rid" undo 2>/dev/null) || { echo 'invalid no'; return; }
  for c in root home; do
    saved=$(jq -r --arg c "$c" '.[$c].original_id // empty' <<< "$volumes")
    [[ -n $saved ]] || continue
    [[ $(subid "$top/@hkk-old-$rid-$c" 2>/dev/null) == "$saved" ]] ||
      { echo 'missing no'; return; }
    live=$(jq -er --arg c "$c" '.[$c].new_id' <<< "$volumes")
    if [[ $(subid "$top/@$c" 2>/dev/null) != "$live" ]]; then possible=no; fi
  done
  if boot_mode "$(jq -er .mode "$file")"; then
    target=$(jq -r '.previous_profile // empty' "$file")
    if ! usable_profile "$target" || ! (require_restore_protocol "$target") 2>/dev/null; then possible=no; fi
  fi
  echo "stored $possible"
}
