summary=$1
plan=$2
interval=$3
[[ -r $summary && -r $plan ]] || exit 0

# Read the atomically published summary once, even if an update races us.
record=$(jq -er '
  select(.installedAt | type == "number" and . > 0 and . == floor) |
  select(.planHash == null or (.planHash | test("^[0-9a-f]{64}$"))) |
  [.installedAt, (.planHash // "unknown")] | @tsv
' "$summary")
IFS=$'\t' read -r installed hash <<< "$record"
current=$(sha256sum < "$plan")
current=${current%% *}
now=$(date +%s)
days=$(( (now - installed) / 86400 ))

due_now() {
  local previous due
  if [[ -f $state ]] && read -r previous due < "$state" &&
     [[ $key == "$previous" && $due =~ ^[0-9]{1,12}$ ]]; then
    (( 10#$due > 0 && now >= 10#$due )) || return 1
  fi
  return 0
}

# Keep separate schedules. A new mismatch overrides any previous snooze.
state=$STATE_DIRECTORY/plan
key="plan-$installed-$hash-$current"
title=''
if [[ $hash == unknown || $hash == "$current" ]]; then
  rm -f -- "$state"
elif due_now; then
  title="Rescue plan out of date"
  body="The recovery plan on this PC has changed. Run sudo hkk-rescue update to refresh Rescue."
fi

if [[ -z $title ]]; then
  (( days >= interval )) || exit 0
  state=$STATE_DIRECTORY/age
  key="age-$installed-$interval"
  due_now || exit 0
  title="Rescue update reminder"
  unit=days
  if (( days == 1 )); then unit=day; fi
  body="Rescue was last installed or updated $days $unit ago. Run sudo hkk-rescue update to refresh it."
fi

if ! answer=$(timeout 130s notify-send --app-name="NixOS Rescue" \
  --icon=drive-harddisk --expire-time=120000 \
  --action="snooze=Remind me in a week" --action="dismiss=Dismiss" \
  "$title" "$body"); then
  # A failed notification must not count as acknowledged.
  exit 1
fi

case "$answer" in
  dismiss)
    if [[ $key == plan-* ]]; then due=0
    else due=$((now + interval * 86400))
    fi ;;
  *) due=$((now + 7 * 86400)) ;;
esac

tmp=$(mktemp "$STATE_DIRECTORY/.reminder.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
printf '%s %s\n' "$key" "$due" > "$tmp"
mv -Tf -- "$tmp" "$state"
