die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

usage="Usage: hkk-install $host [--dry-run]"
case ${1:-} in
  -h|--help) echo "$usage"; exit 0 ;;
  "$host") ;;
  *) die "$usage" ;;
esac
[[ $# == 1 || ( $# == 2 && $2 == --dry-run ) ]] || die "$usage"
[[ $EUID == 0 && -t 0 ]] || die 'Run from an interactive root terminal on the NixOS LiveISO.'
[[ -d /sys/firmware/efi/efivars ]] || die 'Boot in UEFI mode.'
[[ -c /dev/tpmrm0 ]] || echo 'TPM unavailable. Use LUKS passphrases and defer TPM migration.'
[[ -e /etc/NIXOS && ! -L /mnt ]] || die 'Expected a NixOS live system and a safe /mnt.'
exec 9>/run/hkk-install.lock
flock -n 9 || die 'Installation already in progress.'
unset IN_DISKO_TEST password GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
export LC_ALL=C

check_disks() {
  local disk info id name mounts
  local -A seen=()
  mounts=$(findmnt -rn -o TARGET)
  if grep -Eq '^/mnt(/|$)' <<< "$mounts"; then
    die 'Unmount /mnt and its children first. Mount the key medium elsewhere.'
  fi
  for name in "${mappers[@]}"; do
    [[ ! -e /dev/mapper/$name ]] || die "Mapping already open: $name"
  done
  for disk in "${disks[@]}"; do
    [[ -b $disk ]] || die "Missing disk: $disk"
    id=$(stat -Lc '%t:%T' "$disk")
    [[ ! ${seen[$id]+x} ]] || die "Duplicate disk: $disk"
    seen[$id]=1
    info=$(lsblk --json --tree -o NAME,TYPE,RO,MOUNTPOINTS "$disk")
    jq -e '
      .blockdevices | length == 1 and .[0].type == "disk" and
      all(.[0] | recurse(.children[]?);
        (.type == "disk" or .type == "part") and .ro == false and
        all(.mountpoints[]; . == null))
    ' <<< "$info" >/dev/null || die "Disk is in use, read-only or not a whole disk: $disk"
    printf '%s -> ' "$disk"
    lsblk -dn -o PATH,SIZE,MODEL,SERIAL "$disk"
  done
}

printf 'Fresh installation of %s. Disks selected for erasure:\n' "$host"
check_disks
echo 'Disko password prompts (PARTUUID and LUKS name):'
for i in "${!mappers[@]}"; do
  printf '  %s  %s\n' "${part_ids[$i]}" "${mappers[$i]}"
done
read -r -p "Path to the $host age key on removable media: " key
[[ -f $key && -s $key ]] || die 'Missing age identity.'
work=$(mktemp -d /run/hkk-install.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
install -m 0400 -- "$key" "$work/age.key"
recipient=$(age-keygen -y "$work/age.key")
grep -Eq "^[[:space:]]*-[[:space:]]+&${host}[[:space:]]+${recipient}[[:space:]]*$" "$source/.sops.yaml" ||
  die "This is not the age identity of $host."
for file in "${secrets[@]}"; do
  env -i HOME="$work" PATH="$PATH" SOPS_AGE_KEY_FILE="$work/age.key" \
    sops decrypt "$file" >/dev/null || die "Cannot decrypt $file."
done
echo 'Age identity and SOPS files verified.'

# Use the exact flake files for both Disko and nixos-install.
repo="$work/nixos"
[[ -s $source/flake.nix && -s $source/flake.lock ]] || die 'Incomplete flake source.'
[[ ! -e $source/.git && ! -L $source/.git ]] || die 'Unexpected Git metadata in flake source.'
cp -R -- "$source" "$repo"
chmod -R u+rwX,go-w "$repo"

repo_git() {
  git -C "$repo" "$@"
}

export GIT_TERMINAL_PROMPT=0
repo_git init -q -b master
repo_git remote add origin https://github.com/Regeneric/nixos-hkk.git

if [[ -e $PWD/.git && -f $PWD/flake.nix && -f $PWD/packages/hkk-install/install.sh ]]; then
  echo 'Reading Git history from the local repository.'
  repo_git fetch --no-tags "$PWD" refs/heads/master 'refs/remotes/origin/*:refs/remotes/origin/*'
  tip=$(repo_git rev-parse --verify FETCH_HEAD)
  commit=${revision:-$tip}
else
  [[ -n $revision ]] || die 'Missing flake revision. Run from the local repository or use a GitHub flake.'
  echo 'Fetching master history from GitHub.'
  repo_git fetch --no-tags origin refs/heads/master:refs/remotes/origin/master
  tip=$(repo_git rev-parse --verify refs/remotes/origin/master)
  commit=$revision
fi

[[ $commit =~ ^[0-9a-f]{40}$ ]] || die 'Invalid flake revision.'
repo_git merge-base --is-ancestor "$commit" "$tip" || die 'The flake revision is not in the selected master history.'
repo_git update-ref refs/heads/master "$commit"
repo_git read-tree "$commit"
repo_git config branch.master.remote origin
repo_git config branch.master.merge refs/heads/master

changes=$(repo_git status --porcelain --untracked-files=all --ignored)
[[ -z $changes ]] || die 'Flake files differ from the selected commit. Commit local changes before running the installer.'
printf 'Verified master at %s. Upstream: origin/master.\n' "$commit"

if [[ ${2:-} == --dry-run ]]; then
  echo 'Preflight complete. No disks changed.'
  exit 0
fi

echo 'New Secure Boot keys will be generated. UEFI enrollment is manual.'
read -r -p "Type ERASE $host to permanently erase all four disks: " answer
[[ $answer == "ERASE $host" ]] || die 'Cancelled.'
check_disks >/dev/null
bash -e "$disko" --yes-wipe-all-disks

for mount in /mnt /mnt/nix; do
  findmnt -rn -M "$mount" -S "$root" -t btrfs >/dev/null || die "Unexpected filesystem at $mount."
done
findmnt -rn -M /mnt/boot -S "$esp" -t vfat >/dev/null || die 'Wrong system ESP.'
install -d -m 0700 "/mnt${age_path%/*}" "/mnt$pki"
install -m 0400 "$work/age.key" "/mnt$age_path"
rm -- "$work/age.key"
sed "s|$pki/|/mnt$pki/|g" "$sbctl_config" > "$work/sbctl.conf"
sbctl --config "$work/sbctl.conf" create-keys
for name in PK KEK db; do
  base="/mnt$pki/keys/$name/$name"
  [[ -s $base.key && -s $base.pem ]] || die "Missing Secure Boot key pair: $name"
  chmod 0600 "$base.key"
done

target=/mnt/etc/nixos
[[ ! -L /mnt/etc && ! -L $target ]] || die 'Unsafe configuration path.'
mkdir -p /mnt/etc
if [[ -d $target ]]; then
  rmdir -- "$target" || die 'Refusing to overwrite an existing configuration.'
fi
cp -aT -- "$repo" "$target"
installed_commit=$(git -C "$target" rev-parse --verify HEAD)
[[ $installed_commit == "$commit" ]] || die 'Installed Git revision mismatch.'

echo 'Building and installing NixOS on the target disk.'
install_args=(--root /mnt --flake "$target#$host" --no-write-lock-file --no-root-password --no-channel-copy)
if ! nixos-install "${install_args[@]}"; then
  echo 'Disks are prepared. Do not format again. Retry from this live session with:' >&2
  printf 'sudo nixos-install' >&2
  printf ' %q' "${install_args[@]}" >&2
  printf '\n' >&2
  exit 1
fi

cert="/mnt$pki/keys/db/db.pem"
shopt -s nullglob
entries=(/mnt/boot/EFI/Linux/nixos-generation-*.efi)
(( ${#entries[@]} )) || die 'Missing signed NixOS generation.'
for image in /mnt/boot/EFI/systemd/systemd-bootx64.efi "${entries[@]}"; do
  sbverify --cert "$cert" "$image"
done
sync
echo "$host installed. Keep the age key backup. Secure Boot keys have not been enrolled."
echo 'Configuration: /etc/nixos (master tracking origin/master).'
echo 'Boot with LUKS passphrases for root, work and both storage volumes. Rescue stays locked.'
echo 'Optional: after verifying Secure Boot and TPM 2.0, run sudo hkk-secrets-migrate --all.'
echo 'Only after successful migration and PCR policy creation, run sudo hkk-disk-init --init.'
