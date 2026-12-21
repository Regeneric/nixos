# Build the same plan for a preview and a real restore, under the registry lock.
start_restore() (
  local c oldid volumes='{}'
  for c in root home; do
    [[ $mode == "$c" || $mode == both || $mode == combined || ( $mode == system && $c == root ) ]] || continue
    if [[ $phase != single ]]; then
      n=$(jq -er --arg p "$phase" --arg c "$c" '.[$p][$c]' "$record") ||
        fail "Missing $phase snapshot for $c"
    fi
    validate_source "$c" "$n" "$id" "$phase" "$system" >/dev/null
    oldid=$(original_id "$c") || fail "Cannot identify @$c"
    volumes=$(jq -c --arg c "$c" --arg n "$n" --arg old "$oldid" \
      '.[$c]={snapshot:$n,original_id:$old,new_id:null,done:false}' <<< "$volumes")
  done

  begin_transaction "$volumes"
)

begin_transaction() (
  local volumes=$1 undo_of=${2:-} previous previous_generation='' link rid
  if boot_mode "$mode"; then
    select_generation "$system"
    validate_boot_target "$system" "$efi"
  fi
  previous=$(previous_profile)
  if [[ -n $previous ]]; then
    link=$(readlink "$profiles/system")
    previous_generation=${link##*/}
    previous_generation=${previous_generation#system-}
    previous_generation=${previous_generation%-link}
  fi
  if [[ $phase == single || ( $phase == undo && -z $system ) ]]; then system=$previous; fi
  if [[ $dry_run == true ]]; then
    printf 'Dry run: %s (%s) on %s\n' "$mode" "$phase" "$top"
    if [[ $phase == undo ]]; then
      printf 'Undo restore %s. Preserve current subvolumes under a new restore ID.\n' "$undo_of"
      jq -r 'to_entries[] | "  @\(.key) (ID \(.value.original_id)) <- archive ID \(.value.new_id)"' <<< "$volumes"
    else
      jq -r 'to_entries[] | "  @\(.key) (ID \(.value.original_id)) <- snapshot \(.value.snapshot)"' <<< "$volumes"
    fi
    printf 'Previous profile: %s\n' "${previous:-unavailable}"
    if boot_mode "$mode"; then
      printf '  Generate %s boot files for generation %s on %s\n' "$boot_description" "$generation" "$efi"
      if [[ $mode != repair-boot ]]; then printf '  Select profile %s\n' "$system"; fi
    fi
    if [[ $online == true ]]; then printf 'Changes would take effect after reboot.\n'; fi
    return 0
  fi

  rid=$(uuidgen)
  if boot_mode "$mode"; then prepare_boot "$system" "$efi" "$generation" "$rid"; fi
  save -n --arg rid "$rid" --arg id "$id" --arg previous "$previous" \
    --arg undo "$undo_of" --arg previous_generation "$previous_generation" \
    --arg generation "${generation:-}" --arg phase "$phase" --arg mode "$mode" --arg system "$system" --arg efi "$efi" \
    --arg signing_uuid "$signing_uuid" --argjson volumes "$volumes" --argjson online "$online" '
    def optional: if . == "" then null else . end;
    {restore_id:$rid,source_transaction:$id,phase:$phase,mode:$mode,
     undo_of:($undo|optional),system:($system|optional),previous_profile:($previous|optional),
     previous_generation:($previous_generation|optional),
     generation:($generation|optional),signing_uuid:($signing_uuid|optional),
     efi:$efi,status:"restoring",created_at:(now|todateiso8601),volumes:$volumes,online:$online}'
  resume
)

resume() (
  local rid source_id phase system mode efi c n src dst old new oldid newid previous online_restore boot fs undo_of

  [[ -f $journal ]] || fail 'No pending restore'

  online_restore=$(jq -er 'if .online == true then "true" else "false" end' "$journal")
  [[ $online != true || $online_restore == true ]] || fail 'Pending restore requires an offline mount'

  rid=$(jq -er '.restore_id' "$journal")
  valid_id "$rid" || fail 'Invalid restore ID'

  source_id=$(jq -r '.source_transaction' "$journal")
  phase=$(jq -er '.phase' "$journal")

  case $phase in
    pre|post) valid_id "$source_id" || fail 'Invalid source transaction ID';;
    repair) [[ -z $source_id ]] || fail 'Invalid boot repair';;
    single) [[ -z $source_id ]] || fail 'Invalid single restore';;
    undo)
      undo_of=$(jq -er .undo_of "$journal")
      check_undo_journal "$undo_of";;
    *) fail 'Invalid phase';;
  esac

  system=$(jq -r '.system // empty' "$journal")
  [[ $phase == single || $phase == undo || -n $system ]] || fail 'Missing snapshot system'
  mode=$(jq -er '.mode' "$journal")
  efi=$(jq -r '.efi' "$journal")

  case $mode in
    root|home|both) [[ $phase != repair ]] || fail 'Invalid restore phase';;
    system|combined|repair-boot)
      [[ $online == false && $online_restore == false ]] || fail 'Boot operations require an offline mount'
      jq -e 'if .mode=="repair-boot" then .phase=="repair" and .volumes=={}
             else (.phase=="pre" or .phase=="post" or .phase=="undo") and
               ((.volumes | keys) == (if .mode=="system" then ["root"] else ["home","root"] end))
             end' "$journal" >/dev/null || fail 'Unexpected volumes in boot journal'
      generation=$(jq -er '.generation' "$journal") || fail 'Boot journal has no generation number'
      if [[ $cmd == resume ]]; then
        signing_uuid=$(jq -r '.signing_uuid // empty' "$journal")
        validate_boot_target "$system" "$efi"
        prepare_boot "$system" "$efi" "$generation" "$rid"
      fi;;
    *) fail 'Invalid mode';;
  esac

  install -d -m 0700 -- "$archive"
  previous=$(jq -r '.previous_profile // empty' "$journal")
  if [[ -n $previous ]] && ! usable_profile "$previous"; then
    printf 'WARNING: Previous profile no longer available. Skipping GC root.\n' >&2
    update '.previous_profile=null | .previous_generation=null'
    previous=
  fi
  if [[ -n $previous && $mode != repair-boot ]]; then
    install -d -m 0700 -- "$gc"
    if [[ ! -L $gc/$rid ]]; then
      ln -sT -- "$previous" "$gc/$rid"
    fi
    [[ $(readlink "$gc/$rid") == "$previous" ]] || fail 'Archive GC root mismatch'
    sync -f "$gc"
  fi

  for c in root home; do
    n=$(jq -r --arg c "$c" '.volumes[$c].snapshot // 0' "$journal")

    [[ $n != 0 ]] || continue

    dst=$top/@$c
    old=$top/@hkk-old-$rid-$c
    new=$top/@hkk-new-$rid-$c

    oldid=$(jq -er --arg c "$c" '.volumes[$c].original_id' "$journal")
    newid=$(jq -r --arg c "$c" '.volumes[$c].new_id // 0' "$journal")

    if [[ $newid == 0 ]]; then
      [[ -d $dst && $(subid "$dst") == "$oldid" && ! -e $old ]] || fail 'Unexpected original subvolume state'

      if [[ ! -e $new ]]; then
        src=$(validate_source "$c" "$n" "$source_id" "$phase" "$system")
        btrfs subvolume snapshot "$src" "$new"
      fi

      [[ $(btrfs property get -ts "$new" ro) == ro=false ]] || fail 'New subvolume is not writable'

      newid=$(subid "$new")

      sync -f "$top"

      update '.volumes[$c].new_id=$n' --arg c "$c" --arg n "$newid"
    fi
  done

  for c in root home; do
    oldid=$(jq -r --arg c "$c" '.volumes[$c].original_id // empty' "$journal")
    [[ -n $oldid ]] || continue

    dst=$top/@$c
    old=$top/@hkk-old-$rid-$c
    new=$top/@hkk-new-$rid-$c
    newid=$(jq -er --arg c "$c" '.volumes[$c].new_id' "$journal")

    if [[ $phase == undo ]]; then new=$top/@hkk-old-$undo_of-$c; fi
    if [[ $online_restore == true || $phase == undo ]]; then
      if [[ ! -e $old ]]; then
        # After an interrupted exchange, the original is already at $new.
        if [[ $(subid "$dst") == "$oldid" ]]; then
          [[ $(subid "$new") == "$newid" ]] || fail 'Unexpected state before exchange'
          mv --exchange --no-copy -T -- "$dst" "$new"
          sync -f "$top"
        fi

        [[ $(subid "$dst") == "$newid" && $(subid "$new") == "$oldid" ]] || fail 'Unexpected state after exchange'
        mv --no-copy -T -- "$new" "$old"
        sync -f "$top"
      fi
    else
      if [[ ! -e $old ]]; then
        [[ $(subid "$dst") == "$oldid" && $(subid "$new") == "$newid" ]] || fail 'Unexpected state before rename'
        mv -T -- "$dst" "$old"
        sync -f "$top"
      fi

      [[ $(subid "$old") == "$oldid" ]] || fail 'Archived subvolume mismatch'

      if [[ ! -e $dst ]]; then
        [[ $(subid "$new") == "$newid" ]] || fail 'New subvolume missing'
        mv -T -- "$new" "$dst"
        sync -f "$top"
      fi
    fi

    [[ $(subid "$dst") == "$newid" && $(subid "$old") == "$oldid" && ! -e $new ]] || fail 'Restored subvolume mismatch'

    update '.volumes[$c].done=true' --arg c "$c"
  done

  if boot_mode "$mode"; then
    update '.status="installing"'
    publish_boot "$mode" "$system" "$generation" "$rid"
  fi

  if [[ $mode == repair-boot ]]; then
    update '.status="complete"'
    archive_restore "$rid"
    return 0
  fi

  boot=$(cat /proc/sys/kernel/random/boot_id)
  fs=$(findmnt -rn -M "$top" -o UUID)
  valid_id "$boot" || fail 'Cannot identify current boot'
  valid_id "$fs" || fail 'Cannot identify Btrfs filesystem'
  update '.status="awaiting-boot" | .restore_version=1 | .prepared_boot_id=$boot | .filesystem_uuid=$fs' \
    --arg boot "$boot" --arg fs "$fs"
  printf 'Restore %s awaiting boot verification. Reboot into the restored system.\n' "$rid"
  printf 'Original subvolumes preserved as @hkk-old-%s-*\n' "$rid"
)
