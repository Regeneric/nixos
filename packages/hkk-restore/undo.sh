# An undo consumes the archived subvolumes themselves. Reversing the IDs
# preserves nested subvolumes and lets consecutive undos unwind in order.
undo_volumes() {
  archive_volumes "$1" undo | jq -ce 'map_values({original_id:.new_id,new_id:.original_id,done:false})'
}

start_undo() {
  local source=$1 file=$archive/$1.json volumes c live saved path
  local phase=undo mode system='' efi='' id=''
  volumes=$(undo_volumes "$source")
  mode=$(jq -er .mode "$file")
  if boot_mode "$mode"; then
    [[ $online == false ]] || fail 'Boot operations require an offline mount'
    system=$(jq -er .previous_profile "$file") || fail 'Previous system profile unavailable'
    generation=$(jq -r '.previous_generation // empty' "$file")
    efi=$(jq -er .efi "$file")
    if [[ $managed == true ]]; then
      [[ $efi == "$(resolve_efi '')" ]] || fail 'Recorded boot partition does not match the session'
    fi
  elif [[ $verify_store == true ]]; then
    fail 'Use --verify-store with check or a boot operation'
  fi

  for c in root home; do
    live=$(jq -r --arg c "$c" '.[$c].original_id // empty' <<< "$volumes")
    [[ -n $live ]] || continue
    saved=$(jq -er --arg c "$c" '.[$c].new_id' <<< "$volumes")
    path=$top/@hkk-old-$source-$c
    [[ $(original_id "$c") == "$live" ]] || fail "@$c has been replaced since this restore"
    [[ -d $path && $(subid "$path") == "$saved" ]] || fail "Missing or replaced archive for @$c"
    [[ $(btrfs property get -ts "$path" ro) == ro=false ]] || fail "Read-only archive for @$c"
  done
  begin_transaction "$volumes" "$source"
}

# The source history remains intact even after one or both exchanges. Check
# the journal against it before resuming, including a partially published boot.
check_undo_journal() {
  local source=$1 volumes
  volumes=$(undo_volumes "$source")
  jq -e --argjson expected "$volumes" --slurpfile src "$archive/$source.json" '
    .mode == $src[0].mode and .restore_id != .undo_of and
    (.volumes | map_values(.done=false)) == $expected and
    (if .mode=="system" or .mode=="combined" then
       .system == $src[0].previous_profile and .efi == $src[0].efi and
       ($src[0].previous_generation == null or .generation == $src[0].previous_generation)
     else true end)
  ' "$journal" >/dev/null || fail 'Undo journal does not match the source restore'
}
