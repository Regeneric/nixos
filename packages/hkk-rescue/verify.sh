state=/nix/var/hkk-rescue
record=$state/current.json
[[ ! -e $state/pending.json && -f $record && ! -L $record ]]
booted=$(realpath -e /run/booted-system)
[[ $booted == "$(realpath -e /run/current-system)" ]]
uuid=$(jq -er '.filesystem' "$record")
[[ -n $uuid ]]
for pair in /:@root /nix:@nix /var/log:@var_log; do
  mount_path=${pair%:*}
  [[ $(findmnt -rn -t btrfs -M "$mount_path" -o UUID) == "$uuid" &&
     $(findmnt -rn -M "$mount_path" -o FSROOT) == "/${pair#*:}" ]]
done

# Booting an older entry must never confirm the pending candidate.
jq -e --arg system "$booted" '.system == $system' "$record" >/dev/null || exit 0
tmp=$(mktemp "$state/.verified.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
jq '. + {verifiedAt: now | floor}' "$record" > "$tmp"
mv -Tf -- "$tmp" "$state/verified.json"
sync -f "$state"
printf 'Verified Rescue generation %s.\n' "$(jq -er .generation "$record")"
