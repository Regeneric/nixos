set -Eeuo pipefail
shopt -s inherit_errexit nullglob
umask 077
export LC_ALL=C

STATE=/nix/var/hkk-snapshots
GCROOTS=/nix/var/nix/gcroots/hkk-snapshots
PROFILE=/nix/var/nix/profiles/system
PLANS=/nix/var/hkk-restore
CONFIGS=(root home)
KEEP=${HKK_KEEP:-10}
MIN_KEEP=${HKK_MIN_KEEP:-3}
FREE=${HKK_FREE:-20}

fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
valid_id() { [[ $1 =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]]; }
terminal() { case $1 in complete|recovered|restored|abandoned|no-change|build-failed|pruned) return 0;; *) return 1;; esac; }

state() {
  local link gen profile active booted boot_id
  link=$(readlink "$PROFILE")
  [[ ${link##*/} =~ ^system-([0-9]+)-link$ ]] || fail 'Invalid system profile'
  gen=${BASH_REMATCH[1]}
  profile=$(readlink -e "$PROFILE")
  active=$(readlink -e /run/current-system)
  booted=$(readlink -e /run/booted-system)
  boot_id=$(cat /proc/sys/kernel/random/boot_id)
  jq -cn --argjson gen "$gen" --arg p "$profile" --arg a "$active" --arg b "$booted" --arg boot "$boot_id" '{generation:$gen,system:$p,active_system:$a,booted_system:$b,active_generation:(if $p == $a then $gen else null end),boot_id:$boot}'
}

write_record() {
  local tmp
  tmp=$(mktemp "${record%/*}/.record.XXXXXX") || return 1
  if ! jq "$@" > "$tmp" || ! sync -f "$tmp" || ! mv -T -- "$tmp" "$record"; then
    rm -f -- "$tmp"; return 1
  fi
  sync -f "${record%/*}"
}

update() {
  local filter=$1
  shift
  write_record "$@" "($filter) | .updated_at=(now|todateiso8601)" "$record"
}

set_status() { update '.status=$s' --arg s "$1"; }

select_tx() {
  tx=$1; valid_id "$tx" || fail 'Invalid transaction ID'
  record=$STATE/$tx/transaction.json; roots=$GCROOTS/$tx
  [[ -f $record ]] || fail "Transaction not found: $tx"
  jq -es --arg id "$tx" 'length == 1 and (.[0] | .transaction_id==$id and (.schema_version==1 or .schema_version==2) and (.status|type=="string") and (.pre|type=="object") and (.post|type=="object"))' "$record" >/dev/null || fail "Invalid record: $tx"
}

records() {
  local d id
  for d in "$STATE"/*/; do
    id=${d%/}; id=${id##*/}
    if ! jq -ces --arg id "$id" 'select(length==1)|.[0]|select(.transaction_id==$id and (.schema_version==1 or .schema_version==2) and (.status|type=="string"))' "$d/transaction.json" 2>/dev/null; then
      jq -cn --arg id "$id" '{transaction_id:$id,status:"invalid-record"}'
    fi
  done
}

transactions_resolved() {
  jq -e --arg except "${1:-}" --arg allow "${2:-}" '
    all(.[]; .transaction_id == $except or ($allow == "pruning" and .status == "pruning") or
      (.status as $s | ["complete","recovered","restored","abandoned","no-change","build-failed","pruned"] | index($s) != null))
  ' >/dev/null
}

check_restore() {
  [[ ! -e $STATE/.restore.json && ! -L $STATE/.restore.json ]] && return 0
  if [[ -f $STATE/.restore.json && ! -L $STATE/.restore.json ]] &&
     jq -e '.status == "awaiting-boot"' "$STATE/.restore.json" >/dev/null; then
    fail 'Restore awaiting boot verification. Reboot or inspect hkk-restore-verify.service.'
  fi
  fail 'Restore unfinished. Check hkk-restore history --online'
}

check_pending() {
  local all
  check_restore
  [[ ! -e $STATE/.gc.json ]] || fail 'GC maintenance unfinished: run hkk-rebuild gc'
  all=$(records | jq -s '.')
  transactions_resolved "${1:-}" <<< "$all" || fail 'Unresolved transactions: run hkk-rebuild status'
}

remove_roots() {
  if [[ -d $roots ]]; then
    rm -f -- "$roots/before" "$roots/active" "$roots/booted" "$roots/target" && rmdir -- "$roots" && sync -f "$GCROOTS"
  fi
}

root_closure() {
  nix-store --add-root "$roots/$1" --realise "$2" >/dev/null
}

# Read Snapper's machine-readable inventory, including orphaned snapshots.
inventory() {
  snapper --jsonout -c "$1" list --disable-used-space --columns number,type,pre-number,cleanup,userdata | jq -ce --arg c "$1" '.[$c]|if type=="array" then . else error("Invalid Snapper inventory") end'
}

snap_state() {
  jq -ce '{system:.active_system,generation:(if has("active_generation") then .active_generation else .generation end)}' <<< "$1"
}

snap_dir() {
  case $1 in
    root) printf '/.snapshots/%s/snapshot\n' "$2";;
    home) printf '/home/.snapshots/%s/snapshot\n' "$2";;
    *) fail 'Invalid config';;
  esac
}

# Output the actual matching snapshot number, or 0 if absent.
# allow_missing is used only while resuming a previously journaled deletion.
lookup() {
  local c=$1 p=$2 s=$3 allow_missing=${4:-false} list n expected gen sys pre path
  expected=$(jq -r --arg c "$c" --arg p "$p" '.[$p][$c] // 0' "$record")
  gen=$(jq -r '.generation // "unprofiled"' <<< "$s")
  sys=$(jq -r '.system' <<< "$s")
  pre=$(jq -r --arg c "$c" '.pre[$c] // 0' "$record")
  list=$(inventory "$c")

  n=$(jq -er --arg id "$tx" --arg p "$p" --arg gen "$gen" --arg sys "$sys" --argjson pre "$pre" --argjson expected "$expected" '
    map(select((.userdata.transaction_id==$id and (.userdata.phase==$p or .type==$p)) or ($expected>0 and .number==$expected))) |
    if length==0 then 0 elif length!=1 then error("Duplicate snapshot") else .[0]|
      if .type==$p and .userdata.transaction_id==$id and .userdata.phase==$p and .userdata.generation==$gen and .userdata.system==$sys and (.cleanup//"")=="" and ($p!="post" or .["pre-number"]==$pre) and ($expected==0 or .number==$expected) then .number else error("Snapshot metadata mismatch") end end' <<< "$list")

  if (( n == 0 )); then
    [[ $expected == 0 || $allow_missing == true ]] || fail "Missing $c $p snapshot"
  else
    path=$(snap_dir "$c" "$n")
    [[ $(btrfs property get -ts "$path" ro) == ro=true ]] || fail "Snapshot not read-only: $path"
  fi

  printf '%s\n' "$n"
}

record_number() {
  update '.[$p][$c]=$n' --arg p "$2" --arg c "$1" --argjson n "$3"
}

make_snapshot() {
  local c=$1 p=$2 s=$3 n gen sys pre
  local -a args
  n=$(lookup "$c" "$p" "$s")

  if (( n == 0 )); then
    gen=$(jq -r '.generation // "unprofiled"' <<< "$s")
    sys=$(jq -er '.system' <<< "$s")

    args=(snapper -c "$c" create --type "$p" --print-number --description "NixOS generation $gen $p" --userdata "transaction_id=$tx,phase=$p,generation=$gen,system=$sys")

    if [[ $p == post ]]; then
      pre=$(jq -er --arg c "$c" '.pre[$c]' "$record")
      args+=(--pre-number "$pre")
    fi

    n=$("${args[@]}")
    [[ $n =~ ^[1-9][0-9]*$ ]] || fail "Invalid snapshot number: $n"
  fi

  record_number "$c" "$p" "$n"
  [[ $(lookup "$c" "$p" "$s") == "$n" ]] || fail 'Snapshot verification failed'
}

on_exit() {
  local rc=$? old
  trap - EXIT; trap '' INT TERM

  if (( rc != 0 )); then
    old=$(jq -r '.status' "$record" 2>/dev/null || true)

    if [[ $old == building ]]; then
      if remove_roots; then
        update '.status="build-failed"|.exit_code=$rc' --argjson rc "$rc" || true
      fi
    elif ! terminal "$old" && [[ $old != pruning ]]; then
      update '.status="failed"|.failed_phase=$p|.exit_code=$rc' --arg p "$old" --argjson rc "$rc" || true
    fi

    printf 'Transaction interrupted: %s\n' "$tx" >&2
  fi

  exit "$rc"
}

arm() {
  trap on_exit EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
}

disarm() { trap - EXIT INT TERM; }

new_tx() {
  local action=$1 host=$2 git_head=$3 dirty=$4 before=$5 origin=$6 tmp

  tx=$(uuidgen)
  roots=$GCROOTS/$tx
  tmp=$STATE/.new-$tx

  mkdir -m 700 -- "$tmp"
  record=$tmp/transaction.json

  write_record -n --arg id "$tx" --arg action "$action" --arg host "$host" --arg git "$git_head" --argjson dirty "$dirty" --argjson before "$before" --arg origin "$origin" '{schema_version:2,transaction_id:$id,created_at:(now|todateiso8601),status:"building",action:$action,host:$host,git_head:$git,git_dirty:$dirty,before:$before,target_system:null,after:null,origin:$origin,protected:false,pre:{},post:{}}'

  mv -T -- "$tmp" "$STATE/$tx"
  sync -f "$STATE"
  record=$STATE/$tx/transaction.json

  arm
  mkdir -m 700 -- "$roots"

  root_closure before "$(jq -er '.system' <<< "$before")"
  root_closure active "$(jq -er '.active_system' <<< "$before")"
  root_closure booted "$(jq -er '.booted_system' <<< "$before")"
}

valid_plan() {
  [[ -f $1 && ! -L $1 ]] || return 1
  jq -es --arg host "$2" '
    def uuid: type == "string" and test("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$");
    length == 1 and (.[0] |
      (if .schemaVersion == 1 and (has("firmware") | not) then .efi
       elif .schemaVersion == 2 and (has("efi") | not) and (has("secureBootLuks") | not)
         and .firmware.loader == "raspberrypi-kernel" and .firmware.mountpoint == "/boot/firmware"
       then .firmware else null end) as $boot |
      (.host | type == "string" and length > 0) and
      ($host == "" or .host == $host) and
      .root.filesystem == "btrfs" and $boot.filesystem == "vfat" and
      (.root.partuuid | uuid) and ($boot.partuuid | uuid) and
      .root.partuuid != $boot.partuuid and
      (if .root.encrypted == true then (.root.mapper | type == "string" and length > 0)
       else .root.encrypted == false and .root.mapper == null end) and
      ([$boot.mountpoint, (.subvolumes | .root, .home, .nix, .snapshots, .homeSnapshots)]
       | all(type == "string" and length > 0)))
  ' "$1" >/dev/null
}

# Publish a pair of regular files on @nix under the transaction lock. Rescue
# must be able to read them without following links into its own Nix store.
publish_plan() (
  local system=$1 host=$2 source current stage entry
  source=$system/hkk-restore/host.json
  current=$PLANS/host.json

  # Older generations have no plan. Retain the last known layout.
  if [[ ! -e $source && ! -L $source ]]; then
    printf 'WARNING: No recovery plan in %s, keeping existing plans.\n' "$system" >&2
    return 0
  fi

  valid_plan "$source" "$host" || fail "Invalid recovery plan for $system"

  [[ ! -L $PLANS ]] || fail 'Recovery plan directory is a symlink'
  if [[ -d $PLANS ]]; then
    shopt -s dotglob
    for entry in "$PLANS"/*; do
      [[ ( $entry == "$current" || $entry == "$PLANS/host.previous.json" ) &&
         -f $entry && ! -L $entry ]] || fail "Unexpected recovery plan entry: $entry"
    done
    if [[ -f $current && $(<"$source") == "$(<"$current")" ]]; then
      return 0
    fi
  fi

  stage=$(mktemp -d "$PLANS.XXXXXX")
  trap 'if [[ -d $stage ]]; then
    rm -f -- "$stage/host.json" "$stage/host.previous.json"
    rmdir -- "$stage"
  fi' EXIT
  install -m 0600 -- "$source" "$stage/host.json"
  if valid_plan "$current" "$host"; then
    install -m 0600 -- "$current" "$stage/host.previous.json"
  elif valid_plan "$PLANS/host.previous.json" "$host"; then
    install -m 0600 -- "$PLANS/host.previous.json" "$stage/host.previous.json"
  fi
  sync -f "$stage"
  if [[ -d $PLANS ]]; then
    mv -T --exchange --no-copy -- "$stage" "$PLANS"
  else
    mv -T --no-copy -- "$stage" "$PLANS"
  fi
  sync -f "$PLANS"
)

# Bootstrap a fresh installation or retry publication after a committed
# switch/boot. Never infer success just from the system profile symlink.
reconcile_plan() {
  local all=$1 now system source host
  system=$(readlink -e /run/current-system) || return 0
  source=$system/hkk-restore/host.json
  [[ -f $source ]] || return 0
  [[ ! -f $PLANS/host.json || $(<"$source") != "$(<"$PLANS/host.json")" ]] || return 0
  transactions_resolved <<< "$all" || return 0
  [[ $(systemctl is-system-running 2>/dev/null || true) == running ]] || return 0
  now=$(state)
  host=$(jq -er --argjson now "$now" '
    select($now.active_system == $now.system) |
    if length == 0 and $now.booted_system == $now.system then ""
    else
      map(select((.status=="complete" or .status=="recovered") and
                 (.action=="switch" or .action=="boot") and
                 .target_system==$now.system and .after.generation==$now.generation)) |
      last.host // empty
    end
  ' <<< "$all") || return 0
  publish_plan "$system" "$host"
}

# Verify target activation without confusing a temporary test with the profile.
verify_after() {
  local current=$1 action target

  action=$(jq -er '.action' "$record")
  target=$(jq -er '.target_system' "$record")

  jq -e --arg a "$action" --arg t "$target" --argjson now "$current" '
    $now.active_system==$t and (if $a=="test" then $now.system==.before.system else $now.system==$t end) and
    (if $a=="boot" then $now.booted_system==$t and $now.boot_id!=.before.boot_id else true end)' "$record" >/dev/null
}

finish() {
  local outcome=$1 current=$2 c pre_state post_state old_after n

  verify_after "$current" || fail 'Target is not active in the expected profile/boot'

  pre_state=$(snap_state "$(jq -c '.before' "$record")")

  for c in "${CONFIGS[@]}"; do
    n=$(lookup "$c" pre "$pre_state")
    (( n>0 )) || fail "Missing PRE: $c"
    record_number "$c" pre "$n"
  done

  old_after=$(jq -c '.after' "$record")

  if [[ $old_after == null ]]; then
    update '.after=$s' --argjson s "$current"
  else
    [[ $(snap_state "$old_after") == "$(snap_state "$current")" ]] || fail 'Recorded POST state differs from current system'
  fi

  post_state=$(snap_state "$(jq -c '.after' "$record")")

  set_status post
  for c in "${CONFIGS[@]}"; do
    make_snapshot "$c" post "$post_state"
  done

  sync
  set_status "$outcome"
  disarm

  printf 'Transaction %s: %s\n' "$tx" "$outcome"

  # Commit first: a failed POST or journal write must leave both plans intact.
  # The boot-complete timer retries a missed publication.
  if jq -e '.action=="switch" or .action=="boot"' "$record" >/dev/null; then
    publish_plan "$(jq -er '.target_system' "$record")" "$(jq -er '.host' "$record")"
  fi
}

activate() {
  local action=$1 target=$2 before=$3 c s current active profile

  [[ -x $target/bin/switch-to-configuration ]] || fail 'Invalid target closure'
  update '.target_system=$t' --arg t "$target"
  [[ $(state) == "$before" ]] || fail 'System changed during build'

  active=$(jq -r '.active_system' <<< "$before")
  profile=$(jq -r '.system' <<< "$before")

  if [[ $target == "$active" && ( $action == test || $target == "$profile" ) ]]; then
    remove_roots
    set_status no-change
    disarm
    printf 'System unchanged. No snapshots created.\n'
    return
  fi

  set_status pre
  s=$(snap_state "$before")

  for c in "${CONFIGS[@]}"; do
    make_snapshot "$c" pre "$s"
  done

  sync
  set_status activating

  unset NIXOS_NO_CHECK
  "$active/sw/bin/nixos-rebuild" "$action" --store-path "$target"

  current=$(state)

  if [[ $action == boot ]]; then
    jq -e --arg t "$target" --arg a "$active" '.system==$t and .active_system==$a' <<< "$current" >/dev/null || fail 'Boot scheduling verification failed'
    update '.scheduled=$s|.status="awaiting-boot"' --argjson s "$current"
    disarm
    printf 'Transaction %s: awaiting reboot\n' "$tx"
  else
    finish complete "$current"
  fi
}

show_list() {
  records | jq -rs 'sort_by(.created_at//"")|reverse|(["TRANSACTION","ACTION","STATUS","PROFILE FROM","PROFILE TO","ROOT PRE/POST","HOME PRE/POST","PIN"],(.[]|[.transaction_id,.action//"-",.status,.before.generation//"-",.after.generation//.scheduled.generation//"-",([.pre.root//"-",.post.root//"-"]|join("/")),([.pre.home//"-",.post.home//"-"]|join("/")),(.protected//false)]))|@tsv' | column -t -s $'\t'
}

inspect_tx() {
  local status p c s n expect name dest actual rc=0

  select_tx "$1"
  jq . "$record"
  status=$(jq -r '.status' "$record")

  case $status in
    no-change|build-failed|pruned)
      [[ ! -e $roots ]] || fail 'Unexpected retained GC roots'
      return;;
  esac

  for name in before active booted target; do
    case $name in
      before) dest=$(jq -r '.before.system//empty' "$record");;
      active)
        [[ $(jq -r '.schema_version' "$record") == 2 ]] || continue
        dest=$(jq -r '.before.active_system//empty' "$record");;
      booted) dest=$(jq -r '.before.booted_system//empty' "$record");;
      target) dest=$(jq -r '.target_system//empty' "$record");;
    esac

    if [[ -n $dest && -L $roots/$name ]] && actual=$(readlink -e "$roots/$name") && [[ $actual == "$dest" ]]; then
      printf '%s: OK -> %s\n' "$name" "$actual"
    else
      printf '%s: missing/mismatch\n' "$name"
      rc=1
    fi
  done

  for p in pre post; do
    if [[ $p == pre ]]; then
      s=$(jq -c '.before' "$record")
    else
      s=$(jq -c '.after' "$record")
    fi

    if [[ $s == null ]]; then
      [[ $status == restored && $p == post ]] || { rc=1; continue; }
      # No activation was recorded. Still check for orphaned snapshots.
      s='{}'
    fi

    s=$(snap_state "$s")

    for c in "${CONFIGS[@]}"; do
      n=$(lookup "$c" "$p" "$s")
      expect=$(jq -r --arg p "$p" --arg c "$c" '.[$p][$c]//0' "$record")

      if [[ $status == restored && $p == post && $n == 0 && $expect == 0 ]]; then
        printf '%s post: not recorded before restore\n' "$c"
        continue
      fi
      printf '%s %s: %s (recorded %s)\n' "$c" "$p" "$n" "$expect"

      if [[ $n == 0 || $n != "$expect" ]]; then
        rc=1
      fi
    done
  done

  terminal "$status" || rc=1
  return "$rc"
}

# Adopt only orphaned snapshots with matching metadata.
abandon() {
  local p c s n

  for p in pre post; do
    if [[ $p == pre ]]; then
      s=$(jq -c '.before' "$record")
    else
      s=$(jq -c '.after' "$record")
    fi

    [[ $s != null ]] || continue
    s=$(snap_state "$s")

    for c in "${CONFIGS[@]}"; do
      n=$(lookup "$c" "$p" "$s")

      if (( n>0 )); then
        record_number "$c" "$p" "$n"
      fi
    done
  done

  update '.status="abandoned"|.protected=true|.recovery_observed=$s' --argjson s "$(state)"
}

prune() {
  local status original p c s n list count expected present missing

  select_tx "$1"
  status=$(jq -r '.status' "$record")

  [[ $(jq -r '.protected//false' "$record") == false ]] || fail 'Transaction is protected'

  case $status in
    complete|recovered|restored|abandoned|pruning) ;;
    *) fail "Cannot prune $status";;
  esac

  original=$(jq -r '.prune_from//.status' "$record")
  missing=false
  [[ $status != pruning ]] || missing=true

  # Reject unrecorded references before deleting any snapshot.
  for c in "${CONFIGS[@]}"; do
    list=$(inventory "$c")
    expected=$(jq -c --arg c "$c" '[.pre[$c],.post[$c]]|map(select(.!=null))|sort' "$record")
    present=$(jq -c --arg id "$tx" '[.[]|select(.userdata.transaction_id==$id)|.number]|sort' <<< "$list")

    jq -ne --argjson e "$expected" --argjson a "$present" --argjson m "$missing" '($a-$e|length)==0 and ($m or $a==$e)' >/dev/null || fail 'Unrecorded or missing snapshot references'
  done

  for p in pre post; do
    if [[ $p == pre ]]; then
      s=$(jq -c '.before' "$record")
    else
      s=$(jq -c '.after' "$record")
    fi

    for c in "${CONFIGS[@]}"; do
      expected=$(jq -r --arg p "$p" --arg c "$c" '.[$p][$c]//0' "$record")

      if [[ $expected == 0 && ( $original == abandoned || ( $original == restored && $p == post ) ) ]]; then
        continue
      fi

      [[ $expected != 0 && $s != null ]] || fail 'Incomplete snapshot pair'

      lookup "$c" "$p" "$(snap_state "$s")" "$missing" >/dev/null
    done
  done

  update '.status="pruning"|.prune_from=$s' --arg s "$original"

  for p in post pre; do
    if [[ $p == pre ]]; then
      s=$(jq -c '.before' "$record")
    else
      s=$(jq -c '.after' "$record")
    fi

    for c in "${CONFIGS[@]}"; do
      expected=$(jq -r --arg p "$p" --arg c "$c" '.[$p][$c]//0' "$record")
      [[ $expected != 0 ]] || continue

      n=$(lookup "$c" "$p" "$(snap_state "$s")" true)

      if (( n>0 )); then
        snapper -c "$c" delete "$n"
      fi
    done
  done

  for c in "${CONFIGS[@]}"; do
    list=$(inventory "$c")
    count=$(jq --arg id "$tx" '[.[]|select(.userdata.transaction_id==$id)]|length' <<< "$list")
    (( count==0 )) || fail 'Unrecorded snapshots remain'
  done

  sync
  remove_roots
  set_status pruned

  printf 'Pruned %s\n' "$tx"
}

cleanup() {
  local all id used count
  local -a ids pending_ids

  [[ $KEEP =~ ^[0-9]+$ && $MIN_KEEP =~ ^[0-9]+$ && $FREE =~ ^[0-9]+$ ]] || fail 'Invalid retention settings'
  (( KEEP>=MIN_KEEP && MIN_KEEP>=1 && FREE<100 )) || fail 'Invalid retention bounds'

  check_restore
  [[ ! -e $STATE/.gc.json ]] || fail 'GC maintenance unfinished: run hkk-rebuild gc'

  all=$(records | jq -s '.')

  transactions_resolved '' pruning <<< "$all" || fail 'Unresolved transaction; cleanup refused'

  mapfile -t pending_ids < <(jq -r '.[]|select(.status=="pruning")|.transaction_id' <<< "$all")

  for id in "${pending_ids[@]}"; do
    prune "$id"
  done

  if [[ $# == 2 && $1 == --drop ]]; then
    prune "$2"
    return
  fi

  [[ $# == 0 ]] || fail 'Usage: hkk-rebuild cleanup [--drop UUID]'

  all=$(records | jq -s '.')

  mapfile -t ids < <(jq -r '[.[]|select((.status=="complete" or .status=="recovered" or .status=="restored") and (.protected//false)==false)]|sort_by(.created_at)|.[].transaction_id' <<< "$all")

  count=${#ids[@]}

  for id in "${ids[@]}"; do
    used=$(df --output=pcent / | tail -n 1 | tr -dc '0-9')
    [[ $used =~ ^[0-9]+$ ]] || fail 'Cannot determine free space'

    if (( count>KEEP || (count>MIN_KEEP && 100-used<FREE) )); then
      prune "$id"
      (( count-=1 ))
      btrfs subvolume sync /
    else
      break
    fi
  done

  used=$(df --output=pcent / | tail -n 1 | tr -dc '0-9')

  if (( 100-used<FREE )); then
    printf 'WARNING: free space below %s%%; protected/minimum history retained\n' "$FREE" >&2
  fi
}

# Native generation pruning is explicit, never a timer action.
# Pin obsolete closures until bootloader entries are refreshed.
native_gc() {
  local current profile active booted all id name dest link gen idx=0 candidates='{}' gcdir entry
  local -a entries delete_ids=()
  local -A pinned=()

  check_restore

  current=$(state)
  profile=$(jq -er '.system' <<< "$current")
  active=$(jq -er '.active_system' <<< "$current")
  booted=$(jq -er '.booted_system' <<< "$current")

  [[ $active == "$profile" ]] || fail 'GC requires active system equal to profile'

  gcdir=$GCROOTS/maintenance

  if [[ ! -e $STATE/.gc.json ]]; then
    cleanup
    check_pending
    [[ $(state) == "$current" ]] || fail 'System changed during cleanup'

    pinned["$profile"]=1
    pinned["$booted"]=1

    all=$(records | jq -s '.')

    mapfile -t entries < <(jq -r '.[]|select(.status=="complete" or .status=="recovered" or .status=="restored" or .status=="abandoned")|.transaction_id' <<< "$all")

    for id in "${entries[@]}"; do
      select_tx "$id"
      install -d -m 0700 -- "$roots"

      for name in before active booted target; do
        case $name in
          before) dest=$(jq -r '.before.system//empty' "$record");;
          active) dest=$(jq -r '.before.active_system//empty' "$record");;
          booted) dest=$(jq -r '.before.booted_system//empty' "$record");;
          target) dest=$(jq -r '.target_system//empty' "$record");;
        esac

        [[ -n $dest ]] || continue
        [[ -d $dest ]] || fail "Retained closure missing: $dest"

        if [[ ! -L $roots/$name ]]; then
          root_closure "$name" "$dest"
        fi

        [[ $(readlink -e "$roots/$name") == "$dest" ]] || fail 'Retained GC root mismatch'

        pinned["$dest"]=1
      done
    done

    for link in /nix/var/nix/gcroots/hkk-restores/*; do
      [[ -L $link ]] || fail 'Unexpected restore GC root'
      dest=$(readlink -e "$link")
      pinned["$dest"]=1
    done

    mapfile -t entries < <(for link in "$PROFILE"-*-link; do gen=${link##*/}; [[ $gen =~ ^system-([0-9]+)-link$ ]] || continue; printf '%s\t%s\n' "${BASH_REMATCH[1]}" "$link"; done | sort -rn)

    for entry in "${entries[@]}"; do
      IFS=$'\t' read -r gen link <<< "$entry"

      dest=$(readlink -e "$link")
      (( idx+=1 ))

      if (( idx>KEEP )) && [[ -z ${pinned[$dest]+yes} ]]; then
        candidates=$(jq -c --arg n "$gen" --arg p "$dest" '.[$n]=$p' <<< "$candidates")
      fi
    done

    record=$STATE/.gc.json

    write_record -n --arg p "$profile" --argjson c "$candidates" '{status:"pruning",profile:$p,generations:$c,created_at:(now|todateiso8601)}'
  fi

  record=$STATE/.gc.json

  [[ $(jq -er '.profile' "$record") == "$profile" ]] || fail 'Profile changed during GC maintenance'

  install -d -m 0700 -- "$gcdir"

  mapfile -t entries < <(jq -r '.generations|keys[]' "$record")

  # If interrupted after bootloader refresh, only release temporary roots.
  if [[ $(jq -r '.status' "$record") != refreshed ]]; then
    for gen in "${entries[@]}"; do
      [[ $gen =~ ^[0-9]+$ ]] || fail 'Invalid generation in GC journal'

      dest=$(jq -er --arg n "$gen" '.generations[$n]' "$record")
      link=$PROFILE-$gen-link

      [[ $dest != "$profile" && $dest != "$booted" ]] || fail 'Refusing to delete active/booted closure'

      if [[ ! -L $gcdir/$gen ]]; then
        nix-store --add-root "$gcdir/$gen" --realise "$dest" >/dev/null
      fi

      [[ $(readlink -e "$gcdir/$gen") == "$dest" ]] || fail 'Maintenance GC root mismatch'

      if [[ -L $link ]]; then
        [[ $(readlink -e "$link") == "$dest" ]] || fail 'Generation changed'
        delete_ids+=("$gen")
      fi
    done

    sync -f "$gcdir"

    if (( ${#delete_ids[@]}>0 )); then
      nix-env --profile "$PROFILE" --delete-generations "${delete_ids[@]}"
    fi

    [[ $(state) == "$current" ]] || fail 'System changed during GC maintenance'

    set_status bootloader
    unset NIXOS_NO_CHECK

    "$profile/bin/switch-to-configuration" boot

    set_status refreshed
  fi

  for gen in "${entries[@]}"; do
    [[ $gen =~ ^[0-9]+$ ]] || fail 'Invalid generation'
    rm -f -- "$gcdir/$gen"
  done

  rmdir -- "$gcdir"
  sync -f "$GCROOTS"

  rm -f -- "$record"
  sync -f "$STATE"

  nix-store --gc
}

# Called by the incoming NixOS configuration.
guard() {
  local target=$1 action=$2 d count=0

  case $action in
    switch|boot|test) ;;
    *) return 0;;
  esac

  if systemd-detect-virt --chroot >/dev/null 2>&1 || [[ ! -L /run/current-system ]]; then
    return 0
  fi

  [[ -f $STATE/transaction.lock ]] || fail 'Use hkk-rebuild for activation'

  if flock -n -E 75 "$STATE/transaction.lock" true; then
    fail 'No transaction lock: use hkk-rebuild'
  else
    [[ $? == 75 ]] || fail 'Cannot verify lock'
  fi

  if [[ $action == boot && -f $STATE/.gc.json ]] && jq -e --arg t "$target" '.status=="bootloader" and .profile==$t' "$STATE/.gc.json" >/dev/null; then
    return 0
  fi

  for d in "$STATE"/*/; do
    if jq -e --arg t "$target" --arg a "$action" '.status=="activating" and .action==$a and .target_system==$t and (.pre.root|type=="number") and (.pre.home|type=="number")' "$d/transaction.json" >/dev/null 2>&1; then
      (( count+=1 ))
    fi
  done

  (( count==1 )) || fail 'No matching activation transaction'
}

usage() {
  cat <<'HELP'
hkk-rebuild switch|boot|test --flake PATH#HOST
hkk-rebuild list | status [UUID]
hkk-rebuild recover UUID finish|abandon
hkk-rebuild rollback UUID pre|post [switch|boot]
hkk-rebuild protect|unprotect UUID
hkk-rebuild cleanup [--drop UUID]
hkk-rebuild gc
Data rollback for the next boot: hkk-restore --help.
HELP
}

[[ $EUID -eq 0 ]] || fail 'Run as root'

cmd=${1:-help}

if [[ $# != 0 ]]; then
  shift
fi

if [[ $cmd == guard ]]; then
  [[ $# == 2 ]] || fail 'Invalid guard arguments'
  guard "$@"
  exit 0
fi

if [[ $cmd == help || $cmd == --help ]]; then
  usage
  exit 0
fi

install -d -m 0700 -- "$STATE" "$GCROOTS"

exec 9>>"$STATE/transaction.lock"

if ! flock -n 9; then
  [[ $cmd == boot-complete || $cmd == cleanup-auto ]] && exit 0
  fail 'Another transaction is running'
fi

case $cmd in
  switch|boot|test)
    [[ $# == 2 && $1 == --flake && $2 == *\#* ]] || fail 'Expected --flake PATH#HOST'

    host=${2##*#}
    repo=${2%#*}

    [[ $host =~ ^[a-zA-Z0-9_-]+$ ]] || fail 'Invalid host'

    repo=$(realpath -e -- "${repo:-.}")
    [[ -f $repo/flake.nix ]] || fail 'Missing flake.nix'

    lock_host=$host
    if [[ $host == hkk-rescue ]]; then lock_host=hkk-pc; fi
    lock="$repo/hosts/$lock_host/flake.lock"
    [[ -f $lock && -s $lock && ! -L $lock ]] ||
      fail "Missing or unsafe $lock. For a new host run hkk-update --init $lock_host"
    jq -e '.nodes[.root].inputs | type == "object"' "$lock" >/dev/null ||
      fail "Invalid lock file: $lock"

    check_pending
    before=$(state)

    head=$(git -c safe.directory="$repo" -C "$repo" rev-parse HEAD)
    dirty=false

    [[ -z $(git --no-optional-locks -c safe.directory="$repo" -C "$repo" status --porcelain) ]] || dirty=true

    new_tx "$cmd" "$host" "$head" "$dirty" "$before" flake

    nix build --no-update-lock-file --reference-lock-file "$lock" \
      --out-link "$roots/target" "$repo#nixosConfigurations.$host.config.system.build.toplevel"

    target=$(readlink -e "$roots/target")
    sync -f "$GCROOTS"

    activate "$cmd" "$target" "$before";;

  list)
    [[ $# == 0 ]] || fail 'Usage: list'
    show_list;;

  status)
    [[ $# -le 1 ]] || fail 'Usage: status [UUID]'

    if [[ $# == 1 ]]; then
      inspect_tx "$1"
    else
      state | jq .
      show_list
      check_pending
    fi;;

  boot-complete)
    [[ $# == 0 ]] || fail 'Invalid arguments'
    [[ ! -e $STATE/.gc.json && ! -e $STATE/.restore.json ]] || exit 0

    all=$(records | jq -s '.')
    id=$(jq -r '[.[]|select(.status=="awaiting-boot")]|if length==1 then .[0].transaction_id else empty end' <<< "$all")

    if [[ -z $id ]]; then
      reconcile_plan "$all"
      exit 0
    fi

    select_tx "$id"
    check_pending "$tx"
    current=$(state)

    if verify_after "$current" && [[ $(systemctl is-system-running 2>/dev/null || true) == running ]]; then
      arm
      finish complete "$current"
    fi;;

  recover)
    [[ $# == 2 ]] || fail 'Usage: recover UUID finish|abandon'

    select_tx "$1"
    check_pending "$tx"

    status=$(jq -r '.status' "$record")

    if terminal "$status" || [[ $status == pruning ]]; then
      fail "Cannot recover $status"
    fi

    case $2 in
      abandon)
        abandon;;

      finish)
        phase=$(jq -r 'if .status=="failed" then .failed_phase else .status end' "$record")

        case $phase in
          activating|post|awaiting-boot) ;;
          *) fail 'Activation was not attempted';;
        esac

        current=$(state)
        verify_after "$current" || fail 'Target not active'

        arm
        finish recovered "$current";;

      *) fail 'Expected finish or abandon';;
    esac;;

  rollback)
    [[ $# == 2 || $# == 3 ]] || fail 'Usage: rollback UUID pre|post [switch|boot]'

    check_pending
    select_tx "$1"

    src=$tx
    action=${3:-switch}

    [[ $action == switch || $action == boot ]] || fail 'Expected switch or boot'

    case $2 in
      pre) side=before;;
      post) side=after;;
      *) fail 'Expected pre or post';;
    esac

    status=$(jq -r '.status' "$record")

    case $status in
      restored)
        jq -e --arg p "$2" '.[$p] | .root != null and .home != null' "$record" >/dev/null ||
          fail "Incomplete $2 snapshot pair";;
      complete|recovered|abandoned) ;;
      *) fail 'Point not available';;
    esac

    target=$(jq -er --arg side "$side" '.[$side].active_system' "$record")

    [[ -x $target/bin/switch-to-configuration ]] || fail 'Closure missing'

    before=$(state)

    new_tx "$action" "$(jq -r '.host' "$STATE/$src/transaction.json")" '' false "$before" "rollback:$src:$2"

    root_closure target "$target"

    activate "$action" "$target" "$before";;

  protect|unprotect)
    check_restore
    [[ ! -e $STATE/.gc.json ]] || fail 'Maintenance pending'
    [[ $# == 1 ]] || fail 'Expected UUID'

    select_tx "$1"
    status=$(jq -r '.status' "$record")

    case $status in
      complete|recovered|restored|abandoned) ;;
      *) fail "Cannot change protection: $status";;
    esac

    if [[ $cmd == protect ]]; then
      update '.protected=true'
    else
      update '.protected=false'
    fi;;

  gc)
    [[ $# == 0 ]] || fail 'Usage: gc'
    native_gc;;

  cleanup)
    cleanup "$@";;

  cleanup-auto)
    [[ $# == 0 ]] || fail 'Invalid arguments'
    [[ ! -e $STATE/.restore.json && ! -e $STATE/.gc.json ]] || exit 0

    all=$(records | jq -s '.')

    if transactions_resolved '' pruning <<< "$all"; then
      cleanup
    fi;;

  *)
    usage
    fail 'Unknown action';;
esac
