#!/usr/bin/env bash
set -euo pipefail

apply_permissions() (
  local dir=$1 owner=$2 group=$3 mode=$4
  cd -- "$dir"
  mountpoint -q -- . || { echo "Not a mount point: $dir" >&2; exit 1; }

  if [[ -n $owner ]]; then chown -- "$owner" .; fi
  if [[ -n $group ]]; then chgrp -- "$group" .; fi
  if [[ -n $mode ]]; then chmod -- "0$mode" .; fi
)

try_primary() {
  local device i
  if (( ${#raw[@]} )); then
    udevadm wait --timeout=5 "${raw[@]}" || return 1
  fi
  for device in "${devices[@]}"; do
    [[ -b $device ]] || return 1
  done
  for i in "${!slots[@]}"; do
    mount "$access" -t "$fs" -o "${options[i]}" "$source" "$base/${slots[i]}" || return 1
  done
}

use_fallback() {
  local slot
  echo "Using $backup for group ${backup##*/}" >&2
  for slot in "${slots[@]}"; do
    if mountpoint -q -- "$base/$slot"; then
      umount -- "$base/$slot"
    fi
  done
  install -d -m 0700 -- "$backup"
  for slot in "${slots[@]}"; do
    mkdir -p -- "$backup/$slot"
    mount -o "$bind" "$backup/$slot" "$base/$slot"
  done
  touch "$base.fallback"
}

case ${1-} in
  permissions)
    shift
    apply_permissions "$@"
    exit 0
    ;;
  prepare) shift ;;
  *) echo "Expected prepare or permissions" >&2; exit 2 ;;
esac

base=$1 backup=$2 source=$3 fs=$4 access=$5 bind=$6
shift 6
if [[ -f $base/ready ]]; then exit 0; fi

devices=() raw=() slots=() options=() owners=() groups=() modes=()
while (( $# )); do
  case $1 in
    --device|--wait-device)
      devices+=("$2")
      if [[ $1 == --wait-device ]]; then raw+=("$2"); fi
      shift 2
      ;;
    --mount)
      slots+=("$2")
      options+=("$3")
      owners+=("$4")
      groups+=("$5")
      modes+=("$6")
      shift 6
      ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

(( ${#slots[@]} > 0 )) || exit 2
install -d -m 0700 -- "$base"
for slot in "${slots[@]}"; do
  mkdir -p -- "$base/$slot"
done

if ! try_primary; then
  use_fallback
fi

for i in "${!slots[@]}"; do
  if [[ -n ${owners[i]}${groups[i]}${modes[i]} ]]; then
    apply_permissions "$base/${slots[i]}" "${owners[i]}" "${groups[i]}" "${modes[i]}"
  fi
done
touch "$base/ready"
