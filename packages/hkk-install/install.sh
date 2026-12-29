die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

usage="Usage: hkk-install HOST [--dry-run | --auto-install]
  --dry-run       Run preflight checks without changing disks.
  --auto-install  Erase the selected disks without the ERASE prompt.
LUKS: use /run/host-secrets/luks/<mapper> when present, otherwise prompt.
Targets for $platform: ${hosts[*]}"
case ${1:-} in
  -h|--help) echo "$usage"; exit 0 ;;
  "") die "$usage" ;;
esac
[[ $# == 1 || ( $# == 2 && ( $2 == --dry-run || $2 == --auto-install ) ) ]] || die "$usage"
host=$1
[[ " ${hosts[*]} " == *" $host "* && $host =~ ^hkk-[a-z]+$ ]] ||
  die "Unsupported target '$host'. $usage"
[[ $(uname -m)-linux == "$platform" ]] || die "Run on a native $platform live system."
[[ $EUID == 0 && -t 0 ]] || die 'Run from an interactive root terminal on the NixOS live system.'
if [[ $platform == x86_64-linux ]]; then
  [[ -d /sys/firmware/efi/efivars ]] || die 'Boot in UEFI mode.'
  [[ -c /dev/tpmrm0 ]] || echo 'TPM unavailable. Use LUKS passphrases and defer TPM migration.'
  if [[ $host == hkk-vm ]]; then
    systemd-detect-virt --vm --quiet || die 'The /dev/vda layout requires a virtual machine.'
  fi
fi
[[ -e /etc/NIXOS && ! -L /mnt ]] || die 'Expected a NixOS live system and a safe /mnt.'
exec 9>/run/hkk-install.lock
flock -n 9 || die 'Installation already in progress.'
unset IN_DISKO_TEST password GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
export LC_ALL=C

work=$(mktemp -d /run/hkk-install.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT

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
repo_git remote add origin https://github.com/Regeneric/nixos.git

if [[ -e $PWD/.git && -f $PWD/flake.nix && -f $PWD/packages/hkk-install/install.sh ]] &&
   [[ -z $revision || $(git rev-parse --verify HEAD) == "$revision" ]]; then
  echo 'Reading Git history from the local repository.'
  repo_git fetch --no-tags "$PWD" refs/heads/master 'refs/remotes/origin/*:refs/remotes/origin/*'
  tip=$(repo_git rev-parse --verify FETCH_HEAD)
else
  echo 'Fetching master history from GitHub.'
  repo_git fetch --no-tags origin refs/heads/master:refs/remotes/origin/master
  tip=$(repo_git rev-parse --verify refs/remotes/origin/master)
fi

# Nix can omit rev when a lock input has changed. In that case only the
# branch tip is eligible, and its complete tree must still match the source.
commit=${revision:-$tip}
[[ $commit =~ ^[0-9a-f]{40}$ ]] || die 'Invalid flake revision.'
repo_git merge-base --is-ancestor "$commit" "$tip" || die 'The flake revision is not in the selected master history.'
repo_git update-ref refs/heads/master "$commit"
repo_git read-tree "$commit"
repo_git config branch.master.remote origin
repo_git config branch.master.merge refs/heads/master

changes=$(repo_git status --porcelain --untracked-files=all --ignored)
[[ -z $changes ]] || die 'Flake files differ from the selected commit. Commit local changes before running the installer.'
printf 'Verified master at %s. Upstream: origin/master.\n' "$commit"

# Disko and nixos-install both use systems.nix with builtins.getFlake.
# Evaluate a private checkout and install the original verified repository.
lock="$repo/hosts/$host/flake.lock"
[[ -s $lock && -f $lock && ! -L $lock && ! -L $repo/hosts/$host ]] ||
  die "Missing or unsafe hosts/$host/flake.lock. Run hkk-update --init $host before installation."
jq -e '.nodes[.root].inputs | type == "object"' "$lock" >/dev/null ||
  die "Invalid hosts/$host/flake.lock."
pinned=$(mktemp -d /run/hkk-flake.XXXXXXXX)
trap 'rm -rf -- "$work" "$pinned"' EXIT
git clone --quiet --local -- "$repo" "$pinned"
[[ $(git -C "$pinned" rev-parse HEAD) == "$commit" ]] || die 'Installation revision mismatch.'
[[ -f $pinned/flake.lock && ! -L $pinned/flake.lock ]] || die 'Unsafe root lock.'
cp -- "$lock" "$pinned/flake.lock"
nix --extra-experimental-features 'nix-command flakes' flake metadata \
  --no-update-lock-file --json "git+file://$pinned" >/dev/null ||
  die "Update hosts/$host/flake.lock before installation."

# Snapshot passphrases outside the checkout before the share can disappear.
# Disko reads one line via echo -n, which also interprets option-only strings.
luks_dir=/run/host-secrets/luks
luks_files=()
if [[ -e $luks_dir || -L $luks_dir ]]; then
  [[ -d $luks_dir && -r $luks_dir && -x $luks_dir ]] || die 'Cannot read LUKS password directory.'
  mkdir -m 0700 "$work/luks"
  shopt -s nullglob
  for file in "$luks_dir"/*; do
    name=${file##*/}
    [[ $name =~ ^[[:alnum:]_.-]+$ && -f $file && ! -L $file && -r $file ]] ||
      die "Invalid LUKS password file: $file"
    install -m 0400 -- "$file" "$work/luks/$name"
    jq -Rse 'test("\\A[^\\x00\\r\\n]+\\n?\\z") and (test("\\A-[neE]+\\n?\\z") | not)' \
      "$work/luks/$name" >/dev/null || die "Invalid LUKS passphrase for $name."
    luks_files+=("$work/luks/$name")
  done
  shopt -u nullglob
fi

# Realise only the selected host's Disko script and public installation data.
plan=$(nix --extra-experimental-features 'nix-command flakes' build --impure --out-link "$work/plan" \
  --print-out-paths --file "$pinned/packages/hkk-install/plan.nix" --argstr luksFiles "${luks_files[*]}" "$host")
jq -e --arg host "$host" --arg system "$platform" '
  .host == $host and .system == $system and
  (.disks | length > 0) and (.encrypted | length > 0) and (.secrets | length > 0)
' "$plan" >/dev/null || die 'Invalid installation plan.'
# Check jq's exit status before accepting any list used for preflight.
jq -er '.disks[]' "$plan" > "$work/disks"
jq -er '.encrypted[].name' "$plan" > "$work/mappers"
jq -er '.encrypted[].uuid' "$plan" > "$work/part-ids"
jq -er '.secrets[]' "$plan" > "$work/secrets"
mapfile -t disks < "$work/disks"
mapfile -t mappers < "$work/mappers"
mapfile -t part_ids < "$work/part-ids"
mapfile -t secrets < "$work/secrets"
root=$(jq -er .root "$plan")
boot_path=$(jq -er .bootPath "$plan")
boot_device=$(jq -er .bootDevice "$plan")
age_path=$(jq -er .agePath "$plan")
disko=$(jq -er .disko "$plan")
[[ -x $disko ]] || die 'Missing Disko installer.'
if [[ $platform == x86_64-linux ]]; then
  pki=$(jq -er .pki "$plan")
  sbctl_config=$(jq -er .sbctlConfig "$plan")
  [[ -s $sbctl_config ]] || die 'Missing sbctl configuration.'
fi

declare -A disk_seq=()
check_disks() {
  local disk info id name mounts seq
  local -A seen=()
  mounts=$(findmnt -rn -o TARGET)
  if grep -Eq '^/mnt(/|$)' <<< "$mounts"; then
    die 'Unmount /mnt and its children first. Mount the key medium elsewhere.'
  fi
  for name in "${mappers[@]}"; do
    [[ ! -e /dev/mapper/$name ]] || die "Mapping already open: $name"
  done
  for disk in "${disks[@]}"; do
    [[ $disk != /dev/disk/by-id/xxx ]] || die "No SSD identifier configured for $host."
    [[ -b $disk ]] || die "Missing disk: $disk"
    id=$(stat -Lc '%t:%T' "$disk")
    [[ ! ${seen[$id]+x} ]] || die "Duplicate disk: $disk"
    seen[$id]=1
    seq=$(blockdev --getdiskseq "$disk")
    [[ -n $seq && ${disk_seq[$disk]:-$seq} == "$seq" ]] || die "Disk replaced: $disk"
    disk_seq[$disk]=$seq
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
echo 'Disko passphrases (PARTUUID, LUKS name, source):'

for i in "${!mappers[@]}"; do
  method='prompt'
  if [[ -f $work/luks/${mappers[$i]} ]]; then method='file'; fi
  printf '  %s  %s  %s\n' "${part_ids[$i]}" "${mappers[$i]}" "$method"
done

if [[ -f /run/host-secrets/age.key ]]; then
  key=/run/host-secrets/age.key
else
  read -r -p "Path to the $host age key on removable media: " key
fi

[[ -f $key && -s $key ]] || die 'Missing age identity.'

install -m 0400 -- "$key" "$work/age.key"
recipient=$(age-keygen -y "$work/age.key")
grep -Eq "^[[:space:]]*-[[:space:]]+&${host}[[:space:]]+${recipient}[[:space:]]*$" "$source/.sops.yaml" || die "This is not the age identity of $host."

for file in "${secrets[@]}"; do
  env -i HOME="$work" PATH="$PATH" SOPS_AGE_KEY_FILE="$work/age.key" sops decrypt "$file" >/dev/null || die "Cannot decrypt $file."
done
echo 'Age identity and SOPS files verified.'

if [[ ${2:-} == --dry-run ]]; then
  echo 'Preflight complete. No disks changed.'
  exit 0
fi

if [[ $platform == x86_64-linux ]]; then
  echo 'New Secure Boot keys will be generated. UEFI enrollment is manual.'
fi
if [[ ${2:-} == --auto-install ]]; then
  echo 'Automatic installation: erasing the listed disks without confirmation.'
else
  read -r -p "Type ERASE $host to permanently erase the listed disks (${#disks[@]}): " answer
  [[ $answer == "ERASE $host" ]] || die 'Cancelled.'
fi
check_disks >/dev/null
bash -e "$disko" --yes-wipe-all-disks
if (( ${#luks_files[@]} )); then rm -- "${luks_files[@]}"; fi

for mount in /mnt /mnt/nix; do
  findmnt -rn -M "$mount" -S "$root" -t btrfs >/dev/null || die "Unexpected filesystem at $mount."
done
findmnt -rn -M "/mnt$boot_path" -S "$boot_device" -t vfat >/dev/null || die "Wrong boot partition at $boot_path."
install -d -m 0700 "/mnt${age_path%/*}"
install -m 0400 "$work/age.key" "/mnt$age_path"
rm -- "$work/age.key"

if [[ $platform == x86_64-linux ]]; then
  install -d -m 0700 "/mnt$pki"
  sed "s|$pki/|/mnt$pki/|g" "$sbctl_config" > "$work/sbctl.conf"
  sbctl --config "$work/sbctl.conf" create-keys
  for name in PK KEK db; do
    base="/mnt$pki/keys/$name/$name"
    [[ -s $base.key && -s $base.pem ]] || die "Missing Secure Boot key pair: $name"
    chmod 0600 "$base.key"
  done
fi

target=/mnt/etc/nixos
[[ ! -L /mnt/etc && ! -L $target ]] || die 'Unsafe configuration path.'
mkdir -p /mnt/etc
if [[ -d $target ]]; then
  rmdir -- "$target" || die 'Refusing to overwrite an existing configuration.'
fi
cp -aT -- "$repo" "$target"
chmod 0755 "$target"
installed_commit=$(git -C "$target" rev-parse --verify HEAD)
[[ $installed_commit == "$commit" ]] || die 'Installed Git revision mismatch.'

echo 'Building and installing NixOS on the target disk.'
install_args=(--root /mnt --file "$pinned/packages/hkk-install/systems.nix" --attr "$host"
  --option extra-experimental-features 'nix-command flakes' --no-root-password --no-channel-copy)
if ! nixos-install "${install_args[@]}"; then
  # Keep only the pinned source for a retry. The EXIT trap still clears secrets.
  trap 'rm -rf -- "$work"' EXIT
  echo 'Disks are prepared. Do not format again. Retry from this live session with:' >&2
  printf 'sudo nixos-install' >&2
  printf ' %q' "${install_args[@]}" >&2
  printf '\n' >&2
  exit 1
fi

if [[ $platform == x86_64-linux ]]; then
  cert="/mnt$pki/keys/db/db.pem"
  shopt -s nullglob
  entries=(/mnt/boot/EFI/Linux/nixos-generation-*.efi)
  (( ${#entries[@]} )) || die 'Missing signed NixOS generation.'
  for image in /mnt/boot/EFI/systemd/systemd-bootx64.efi "${entries[@]}"; do
    sbverify --cert "$cert" "$image"
  done
  echo 'Secure Boot keys have not been enrolled.'
else
  fw=/mnt$boot_path
  grep -Fxq 'os_prefix=nixos/default/' "$fw/config.txt" || die 'Unexpected Pi boot directory.'
  for file in kernel.img initrd cmdline.txt bcm2712-rpi-500.dtb overlays/README overlays/vc4-kms-v3d.dtbo; do
    [[ -s $fw/nixos/default/$file ]] || die "Missing Raspberry Pi boot file: $file"
  done
  generation=$(readlink /mnt/nix/var/nix/profiles/system)
  system=$(readlink "/mnt/nix/var/nix/profiles/${generation##*/}")
  if ! grep -Fqx "$system" "$fw/nixos/default/system-link" ||
     ! grep -Fq "init=$system/init" "$fw/nixos/default/cmdline.txt"; then
    die 'Pi boot files do not select the installed system.'
  fi
fi
sync
echo "$host installed. Keep the age key backup."
echo 'Configuration: /etc/nixos (master tracking origin/master).'
if [[ $host == hkk-pc ]]; then
  echo 'Boot with LUKS passphrases for root, work and both storage volumes. Rescue stays locked.'
else
  echo 'Boot with the root LUKS passphrase.'
fi
if [[ $platform == x86_64-linux ]]; then
  echo 'Before activating the regular host configuration, verify Secure Boot and TPM 2.0.'
  if [[ $host == hkk-vm ]]; then
    echo 'Migrate the age key with sudo hkk-secrets-migrate age.'
  else
    echo 'Migrate both key stores with sudo hkk-secrets-migrate --all.'
  fi
  if [[ $host == hkk-pc ]]; then
    echo 'Only after successful migration and PCR policy creation, run sudo hkk-disk-init --init.'
  fi
fi
