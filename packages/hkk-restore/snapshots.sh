subid() {
  [[ -d $1 && ! -L $1 ]] && btrfs subvolume show "$1" >/dev/null && btrfs inspect-internal rootid "$1"
}

original_id() {
  local c=$1 path=/

  if [[ $online == true ]]; then
    [[ $c == root ]] || path=/home
    [[ $(findmnt -rn -M "$path" -t btrfs -o FSROOT) == "/@$c" &&
       $(findmnt -rn -v -M "$path" -t btrfs -o SOURCE) == "$device" ]] || fail "Expected @$c mounted at $path. Reboot after a previous restore before starting another."
  fi

  subid "$top/@$c"
}

# Read Snapper's metadata off disk, including singles with no rebuild record.
snapshot_rows() {
  local name=$1 base=$2 dir n xml fields
  if [[ ! -d $base || -L $base ]]; then
    printf 'WARNING: Snapshot directory unavailable: %s\n' "$base" >&2
    return 0
  fi
  for dir in "$base"/*; do
    n=${dir##*/}
    [[ $n =~ ^[1-9][0-9]*$ ]] || continue
    xml=$dir/info.xml
    if [[ -L $dir || ! -d $dir/snapshot || -L $dir/snapshot || ! -f $xml || -L $xml ]] ||
       grep -aq '<!DOCTYPE' "$xml" ||
       ! fields=$(xmlstarlet sel -T -t -m "/snapshot[num='$n' and (type='single' or type='pre' or type='post')]" \
         -v 'normalize-space(date)' -o $'\t' -v 'type' -o $'\t' \
         -v 'normalize-space(userdata[key="transaction_id"]/value)' -o $'\t' \
         -v 'normalize-space(description)' "$xml" 2>/dev/null) || [[ -z $fields ]]; then
      printf 'WARNING: Skipping incomplete or invalid snapshot: %s %s\n' "$name" "$n" >&2
      continue
    fi
    printf '%s\t%s\t%s\n' "$name" "$n" "$fields"
  done | jq -Rc 'split("\t") | [.[2], .[0], (.[1]|tonumber), .[3], .[4], .[5]]'
}
