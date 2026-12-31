publish_history() (
  local file=/nix/var/hkk-rebuilds.json tmp previous=/dev/null
  [[ ! -f $file ]] || previous=$file

  tmp=$(mktemp "$file.XXXXXXXX") || return 1
  trap 'rm -f -- "$tmp"' EXIT

  jq -n --slurpfile log "$previous" --slurpfile tx "$record" '
    $tx[0] as $t |
    {
      status: $t.status,
      generation: ($t.after.generation // $t.before.generation),
      finished: $t.updated_at,
      seconds: (($t.updated_at | fromdateiso8601) - ($t.created_at | fromdateiso8601))
    } as $event |
    {
      latest: $event,
      history: (([$event | select(.status == "complete")] + ($log[0].history // []))[:6])
    }
  ' > "$tmp" &&
    chmod 0644 "$tmp" &&
    mv -fT -- "$tmp" "$file"
)

if [[ $cmd == switch ]]; then
  publish_history || printf 'Warning: unable to publish rebuild history.\n' >&2
fi