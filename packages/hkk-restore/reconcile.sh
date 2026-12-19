# Called with transaction.lock held. An unrelated or ambiguous rebuild must
# stay pending, but must not prevent archiving an already verified restore.
pending_rebuild() {
  local dir id file status pending=''
  for dir in "$state"/*/; do
    dir=${dir%/}
    id=${dir##*/}
    file=$dir/transaction.json
    valid_id "$id" && [[ ! -L $dir && -f $file && ! -L $file ]] || return 1
    status=$(jq -ser --arg id "$id" '
      select(length == 1) | .[0] |
      select(.transaction_id == $id and (.schema_version == 1 or .schema_version == 2)) |
      .status | strings
    ' "$file") || return 1
    case $status in
      complete|recovered|restored|abandoned|no-change|build-failed|pruned) continue;;
      failed|activating|post|awaiting-boot)
        [[ -z $pending ]] || return 1
        pending=$file;;
      *) return 1;;
    esac
  done
  printf '%s' "$pending"
}

reconcile_rebuild() {
  local rid=$1 file source=$journal parent
  [[ $cmd == verify-boot ]] || return 0
  jq -e '.status == "complete" and .restore_version == 1 and .verified_boot_id != null and
    (.mode == "system" or .mode == "combined")' "$journal" >/dev/null || return 0

  if ! file=$(pending_rebuild); then
    printf 'WARNING: Ambiguous rebuild registry. Run hkk-rebuild status.\n' >&2
    return 0
  fi
  # Also covers a retry after the rebuild record was saved but before archive.
  [[ -n $file ]] || return 0

  if jq -e '.phase == "undo"' "$journal" >/dev/null; then
    parent=$(jq -er .undo_of "$journal")
    check_undo_journal "$parent"
    source=$archive/$parent.json
  fi

  # Match the original snapshot selection, never just a generation number.
  if ! jq -e --slurpfile src "$source" '
    def number: type == "number" and . > 0 and . == floor;
    $src[0] as $r | .[$r.phase] as $snap |
    (if .status == "failed" then .failed_phase else .status end) as $step |
    ($step == "activating" or $step == "post" or ($step == "awaiting-boot" and .action == "boot")) and
    .transaction_id == $r.source_transaction and (.post | type == "object") and
    (.pre.root | number) and (.pre.home | number) and
    ($r.phase == "pre" or $r.phase == "post") and
    $r.system == (if $r.phase == "pre" then .before else .after end).active_system and
    all($r.volumes | to_entries[]; ($snap[.key] | number) and .value.snapshot == ($snap[.key] | tostring))
  ' "$file" >/dev/null; then
    printf 'WARNING: Unrelated or incomplete rebuild left pending. Run hkk-rebuild status.\n' >&2
    return 0
  fi

  # Preserve failed_phase, scheduled, before/after and the exact PRE/POST set.
  save_record "$file" --slurpfile restore "$journal" '
    .restored_from = .status | .status = "restored" | .protected = true |
    .restore_id = $restore[0].restore_id | .restored_at = $restore[0].verified_at |
    .updated_at = (now | todateiso8601)
  ' "$file"
  printf 'Rebuild %s: restored by %s (protected)\n' "$(jq -r .transaction_id "$file")" "$rid"
}
