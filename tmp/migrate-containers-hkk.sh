#!/usr/bin/env bash
set -Eeuo pipefail

fail() { printf 'Błąd. %s\n' "$*" >&2; exit 1; }
trap 'printf "Przerwano w linii %s.\n" "$LINENO" >&2' ERR

case "${1:-}" in
  --check|--migrate|--resume) mode=$1 ;;
  *) fail "Użyj --check, --migrate lub --resume." ;;
esac
(( EUID == 0 )) || fail "Uruchom jako root."
host=$(cat /proc/sys/kernel/hostname)
case "$host" in
  hkk-pc|hkk-tp|hkk-pi|hkk-vm) ;;
  *) fail "Nieobsługiwany host: $host" ;;
esac

p=/var/lib/nixos-containers
dev=/dev/mapper/cryptroot
flake="/etc/nixos#$host"
cfg="/etc/nixos#nixosConfigurations.$host.config"
for cmd in btrfs blkid findmnt rsync unshare nix hkk-rebuild snapper mv; do
  command -v "$cmd" >/dev/null || fail "Brak $cmd."
done
[[ -b $dev && -d /var/empty ]] || fail "Brak cryptroot lub /var/empty."
[[ -d $p && ! -L $p && $(realpath -e "$p") == "$p" ]] || fail "Sprawdź katalog $p."
[[ $(findmnt -rn -M / -o FSROOT) == /@root ]] || fail "System nie działa z @root."
uuid=$(blkid -s UUID -o value "$dev")
[[ -n $uuid && $(findmnt -rn -M / -o UUID) == "$uuid" ]] || fail "Inny UUID cryptroot."
[[ ! -e $p/.snapshots && ! -L $p/.snapshots ]] || fail "$p/.snapshots już istnieje."

check_tree() {
  local mounts nested
  mounts=$(findmnt -rn -o TARGET)
  if grep -qE '^/var/lib/nixos-containers(/|$)' <<< "$mounts"; then
    fail "W drzewie kontenerów istnieje już montowanie."
  fi
  nested=$(find "$p" -xdev -type d -inum 256 -print -quit)
  [[ -z $nested ]] || fail "Znaleziono podwolumen $nested. Potrzebna jest osobna migracja."
}

# Montowanie najwyższego poziomu Btrfs pozostaje prywatne dla tego procesu.
volumes() {
  unshare --mount --propagation private bash -seu -- "$dev" "$p" "$1" "$mode" <<'COPY'
set -o pipefail
stop() { printf '%s\n' "$*" >&2; exit 1; }
top=/var/empty
mount -t btrfs -o subvolid=5 "$1" "$top"
src=$top/@root$2
dst=$top/@containers
snaps=$top/@containers_snapshots
[[ $top/@root -ef / && $src -ef $2 ]] || stop "Niezgodne źródło danych."

roots=$(findmnt -rn -o FSROOT)
if grep -qE '^/@containers(_snapshots)?(/|$)' <<< "$roots"; then
  stop "Co najmniej jeden docelowy podwolumen jest już zamontowany."
fi
[[ ! -L $dst && ! -L $snaps ]] || stop "Dowiązanie w miejscu podwolumenu."
if [[ -e $dst || -e $snaps ]]; then
  [[ $4 != --migrate ]] || stop "Cel istnieje. Po przerwanym kopiowaniu użyj --resume."
  for d in "$dst" "$snaps"; do
    [[ -d $d && $(stat -c %i "$d") == 256 ]] || stop "Nieprawidłowy podwolumen $d."
    btrfs subvolume show "$d" >/dev/null
  done
  [[ ! -e $dst/.snapshots && ! -L $dst/.snapshots ]] || stop "Cel ma już .snapshots. Sprawdź stan migracji."
  found=$(find "$snaps" -mindepth 1 -print -quit)
  [[ -z $found ]] || stop "Istnieją już snapshoty kontenerów."
  found=$(find "$dst" -xdev -mindepth 1 -type d -inum 256 -print -quit)
  [[ -z $found ]] || stop "Znaleziono zagnieżdżony podwolumen $found."
  echo "Zachowam poprzednią kopię i przygotuję nową z @root."
  retry=yes
else
  [[ $4 != --resume ]] || stop "Brak podwolumenów do wznowienia."
  retry=no
fi
[[ $3 == copy ]] || exit 0

id=$(cat /proc/sys/kernel/random/uuid)
stage=$top/@containers.staging-$id
old=$top/@containers.partial-$id
btrfs subvolume create "$stage"
chmod 700 "$stage"

# Zachowaj strukturę katalogów /var/log, w tym journal, oraz ich prawa i ACL.
# Pomijaj zawartość plików logów, również podczas weryfikacji.
args=(-aHAXS --numeric-ids --include='/*/var/log/**/' --exclude='/*/var/log/**')
rsync "${args[@]}" "$src/" "$stage/"
diffs=$(rsync "${args[@]}" --dry-run --checksum --itemize-changes "$src/" "$stage/")
if [[ -n $diffs ]]; then printf '%s\n' "$diffs" >&2; stop "Kopia różni się od źródła."; fi
install -d -m 750 "$stage/.snapshots"
sync -f "$stage"

move_subvol() { mv -T --no-copy --update=none-fail -- "$1" "$2"; }
if [[ $retry == yes ]]; then
  move_subvol "$dst" "$old"
  echo "Zachowano poprzednią kopię jako ${old##*/}."
  if ! move_subvol "$stage" "$dst"; then
    move_subvol "$old" "$dst"
    stop "Nie udało się podstawić zweryfikowanej kopii."
  fi
else
  btrfs subvolume create "$snaps"
  chmod 750 "$snaps"
  move_subvol "$stage" "$dst"
fi
sync -f "$top"
COPY
}

units() {
  systemctl list-units 'container@*.service' --state="$1" \
    --no-legend --no-pager --plain | awk '{print $1}'
}

verify_mounts() {
  [[ $(findmnt -rn -M "$p" -o FSROOT) == /@containers &&
     $(findmnt -rn -M "$p/.snapshots" -o FSROOT) == /@containers_snapshots &&
     $(findmnt -rn -M "$p" -o UUID) == "$uuid" &&
     $(findmnt -rn -M "$p/.snapshots" -o UUID) == "$uuid" ]]
}

echo "Sprawdzam $host."
check_tree
volumes check
units active
# shellcheck disable=SC2016
nix eval --no-write-lock-file --raw "$cfg.fileSystems" --apply '
  fs: let p = "/var/lib/nixos-containers";
          ok = x: sub: x.fsType == "btrfs" && x.device == "/dev/mapper/cryptroot"
            && builtins.elem ("subvol=/@" + sub) x.options;
  in assert ok fs.${p} "containers";
     assert ok fs.${p + "/.snapshots"} "containers_snapshots";
     "Disko OK\n"'
nix build --no-link --no-update-lock-file "$cfg.system.build.toplevel"
echo "Budowa zakończona."
[[ $mode != --check ]] || exit 0

running=$(units active)
active=()
if [[ -n $running ]]; then mapfile -t active <<< "$running"; fi
resume() {
  if (( ${#active[@]} )); then systemctl start "${active[@]}"; fi
}
trap resume EXIT
if (( ${#active[@]} )); then systemctl stop "${active[@]}"; fi
pending=$(units active,activating,deactivating,reloading)
[[ -z $pending ]] || fail "Kontenery wciąż działają: $pending"
check_tree
volumes copy
pending=$(units active,activating,deactivating,reloading)
[[ -z $pending ]] || fail "W trakcie kopiowania uruchomił się kontener."
opts=compress=zstd:3,noatime,discard=async
mount -t btrfs -o "$opts,subvol=/@containers" "$dev" "$p"
trap 'umount "$p" && resume' EXIT
mount -t btrfs -o "$opts,subvol=/@containers_snapshots" "$dev" "$p/.snapshots"
trap 'umount "$p/.snapshots" && umount "$p" && resume' EXIT
verify_mounts || fail "Błędne montowanie."

# Od chwili wznowienia pracy nowe podwolumeny zawierają aktualne dane.
trap - EXIT
trap 'echo "Nowe dane są aktywne. Nie restartuj hosta i nie odmontowuj podwolumenów przed sprawdzeniem błędu." >&2' ERR
resume
hkk-rebuild switch --flake "$flake"
verify_mounts
findmnt -R "$p"
snapper --no-dbus -c containers list
if (( ${#active[@]} )); then
  for unit in "${active[@]}"; do systemctl is-active --quiet "$unit"; done
fi
systemctl list-units 'container@*.service' --all --no-pager
echo "Migracja $host zakończona."


