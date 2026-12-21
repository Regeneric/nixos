usage() {
  cat <<'HELP'
hkk-restore open HOST [--plan FILE]
hkk-restore close
hkk-restore check [--online | TOP] [--verify-store]
hkk-restore restore TRANSACTION pre|post root|home|both|system|combined
hkk-restore repair-boot [--generation N]
hkk-restore single root|home NUMBER
hkk-restore undo RESTORE-ID
hkk-restore resume
hkk-restore verify-boot
hkk-restore purge [--online | TOP] RESTORE-ID --dry-run | --yes

  --dry-run       Preview restore, single, undo, repair-boot or purge without writing.
                  For purge this replaces --yes.
  --verify-store  Verify contents of the profile closure (check) or
                  target closure (system, combined, repair-boot).
                  This checks contents, not Nix signatures.

hkk-restore list      [--online | TOP] [OPTIONS]             Rebuild transactions
hkk-restore history   [--online | TOP] [OPTIONS]             Restore operations
hkk-restore snapshots [--online | TOP] [root|home] [OPTIONS] Snapper snapshots

  -p, --page N     Page number, starting at 1
  --max-entries N  Entries per page (default 5), newest first

Use TRANSACTION from list for restore, RESTORE-ID from history for undo or purge,
or the volume and number of a single snapshot for single.

Open uses /etc/hkk-restore/hosts/HOST.json by default.
The session mounts /mnt/hkk-restore/HOST read-only between operations.
Close the session before using an independently mounted TOP.

hkk-restore restore --online TRANSACTION pre|post root|home|both
hkk-restore single --online root|home NUMBER
hkk-restore undo --online RESTORE-ID
hkk-restore purge --online RESTORE-ID --yes
hkk-restore resume --online

hkk-restore restore TOP TRANSACTION pre|post root|home|both|system|combined [BOOT]
hkk-restore repair-boot TOP BOOT [--generation N]
hkk-restore single TOP root|home NUMBER
hkk-restore undo TOP RESTORE-ID
hkk-restore resume TOP
hkk-restore purge TOP RESTORE-ID --yes

Snapshot restores keep the originals and await verification after reboot.
Undo exchanges a verified restore's originals with its current subvolumes.
It preserves later writes under a new restore ID. Use that ID to undo the undo.
Undo of system or combined is offline only and reuses the recorded boot partition.
Purge permanently removes archived originals and releases their GC root.
History and Snapper snapshots remain. Online purge requires a verified reboot.
Repeat purge with the same ID and --yes to finish an interrupted purge.
verify-boot retries the systemd check on the running host only.
system and combined require a generation supporting restore protocol 1.
TOP: sole offline mount of the filesystem, subvolid=5.
Offline only: system restores root, profile and boot files. Combined also restores home.
repair-boot rewrites boot files, keeping the profile and subvolumes unchanged.
It selects the current profile or --generation N via loader.conf (EFI)
or os_prefix in config.txt (Raspberry Pi). Use a native rescue system.
BOOT: by-partuuid path of the EFI or Pi firmware partition for manual operations.
Sessions use the host plan. EFI operations (including --dry-run and resume) prompt for the recovery
passphrase if secureboot.luks is present or required. No TPM access is needed.
HELP
}

parse_listing() {
  page=1
  limit=5
  volume=
  while (( $# )); do
    case $1 in
      -p|--page|--max-entries)
        [[ ${2:-} =~ ^[1-9][0-9]{0,8}$ ]] || fail "Expected a positive integer (up to 9 digits) after $1"
        if [[ $1 == --max-entries ]]; then limit=$2; else page=$2; fi
        shift 2;;
      root|home)
        [[ $cmd == snapshots && -z $volume ]] || fail "Unexpected volume: $1"
        volume=$1
        shift;;
      *) fail "Unexpected argument: $1";;
    esac
  done
}

empty_listing() {
  case $cmd in
    list) printf 'No rebuild transactions.\n';;
    history) printf 'No restore history.\n';;
    snapshots) printf 'No snapshots.\n';;
  esac
}

# One JSON array per row. Keep full IDs for copy/paste and sort before slicing.
show_listing() {
  local header rows
  case $cmd in
    list)      header='DATE|TRANSACTION|ACTION|STATUS|PROFILE|ROOT PRE/POST|HOME PRE/POST';;
    history)   header='DATE|RESTORE-ID|MODE|PHASE|STATUS|ARCHIVE|UNDO|ROOT|HOME|SOURCE ID';;
    snapshots) header='DATE|VOLUME|NUMBER|TYPE|TRANSACTION|DESCRIPTION';;
  esac

  rows=$(listing_rows | jq -rs --arg header "$header" --argjson page "$page" --argjson limit "$limit" '
    def cell: if . == null or . == "" then "-"
              else tostring | gsub("[[:cntrl:]]"; " ") end;
    (if ($header | contains("ARCHIVE")) then
       INDEX(.[] | select(.[3]=="undo" and .[4]=="complete"); .[9]) as $used |
       map(if $used[.[1]] != null and .[5] != "purged" and .[5] != "purging"
           then .[5]="consumed" | .[6]="no" else . end)
     else . end) |
    length as $total |
    if $total > 0 then
      ($total / $limit | ceil) as $pages |
      if $page > $pages then "Page \($page) out of range (\($pages) pages)."
      else
        (sort_by(.[0], .[1], .[2]) | reverse) as $sorted |
        ($header | split("|") | @tsv),
        ($sorted[($page-1)*$limit:$page*$limit][] |
          .[0] |= (if type=="string" then sub("T";" ") | sub("Z$";"") else null end) |
          map(cell) | @tsv),
        "Page \($page)/\($pages) (\($total) entries)"
      end
    else empty end')
  if [[ -z $rows ]]; then
    empty_listing
  elif [[ $rows == *$'\n'* ]]; then
    column -t -s $'\t' <<< "${rows%$'\n'*}"
    printf '%s\n' "${rows##*$'\n'}"
  else
    printf '%s\n' "$rows"
  fi
}

listing_rows() {
  local dir file id
  case $cmd in
    list)
      for dir in "$state"/*; do
        id=${dir##*/}
        valid_id "$id" || continue
        [[ -d $dir && ! -L $dir ]] || continue
        registry_row "$dir/transaction.json" "$id"
      done;;
    history)
      for file in "$archive"/*.json "$journal"; do
        [[ -e $file ]] || continue
        id=${file##*/}
        if [[ $file == "$journal" ]]; then id=; else id=${id%.json}; fi
        registry_row "$file" "$id"
      done;;
    snapshots)
      if [[ $volume != home ]]; then snapshot_rows root "$top/@snapshots"; fi
      if [[ $volume != root ]]; then snapshot_rows home "$top/@home_snapshots"; fi;;
  esac
}

registry_row() {
  local file=$1 id=$2 summary='- no'
  if [[ $cmd == history && -n $id && -f $file && ! -L $file ]] && valid_id "$id"; then
    summary=$(archive_summary "$id" "$file")
  fi
  if [[ ! -f $file || -L $file ]] || ! jq -ces --arg cmd "$cmd" --arg id "$id" --arg summary "$summary" '
    def pair($a;$b;$sep): [($a // "-"),($b // "-")] | join($sep);
    select(length == 1) | .[0] | select(.status | type == "string") |
    if $cmd == "list" then
      select(.transaction_id == $id and (.schema_version == 1 or .schema_version == 2)) |
      [.created_at, .transaction_id, .action, .status,
       pair(.before.generation; .after.generation // .scheduled.generation; "->"),
       pair(.pre.root; .post.root; "/"), pair(.pre.home; .post.home; "/")]
    else
      select((.restore_id | type == "string") and ($id == "" or .restore_id == $id)) |
      [.created_at, .restore_id, .mode, .phase,
       (if $id == "" then "pending/" + .status else .status end),
       ($summary | split(" ")[]),
       .volumes.root.snapshot, .volumes.home.snapshot, (.undo_of // .source_transaction)]
    end' "$file" 2>/dev/null; then
    printf 'WARNING: Skipping invalid record: %q\n' "$file" >&2
  fi
}
