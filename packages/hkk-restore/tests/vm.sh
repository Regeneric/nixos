#!/usr/bin/env bash
# Only create partitions on a loop device backed by a new file in the test VM.
set -euo pipefail
trap 'echo "Failed at line $LINENO: $BASH_COMMAND" >&2' ERR
systemd-detect-virt --vm
deps=$1 pi_gen=$2 efi_gen=$3 root_id=$4 pi_id=$5 efi_id=$6
disk=$(mktemp /var/tmp/restore.XXXXXXXX)
truncate -s 2100M "$disk"
loop=$(losetup --find --show -P "$disk")
[[ $loop =~ ^/dev/loop[0-9]+$ ]]
sgdisk -n 1:0:+96M -t 1:0700 -u "1:$pi_id" -n 2:0:+96M -t 2:ef00 -u "2:$efi_id" \
  -n 3:0:0 -t 3:8309 -u "3:$root_id" "$loop"
udevadm settle
pi=${loop}p1 efi=${loop}p2 root=${loop}p3
mkfs.vfat -F32 "$pi"
mkfs.vfat -F32 "$efi"
printf test | cryptsetup luksFormat --type luks2 --pbkdf pbkdf2 --pbkdf-force-iterations 10000 -q "$root" -
printf test | cryptsetup open "$root" testdisk -
mkfs.btrfs /dev/mapper/testdisk
top=/mnt/test
mkdir -p "$top" /mnt/boot
mount -o subvolid=5 /dev/mapper/testdisk "$top"
for sub in root nix home snapshots home_snapshots; do
  btrfs subvolume create "$top/@$sub"
done
nix=$top/@nix
profiles=$nix/var/nix/profiles
state=$nix/var/hkk-snapshots
mkdir -p "$nix/store" "$profiles" "$state" "$nix/var/hkk-restore"
xargs -d '\n' cp -a -t "$nix/store" < "$deps/store-paths"
nix-store --store "local?real=$nix/store&state=$nix/var/nix" --load-db < "$deps/registration"
ln -s "$pi_gen" "$profiles/system-1-link"
ln -s "$efi_gen" "$profiles/system-2-link"
ln -s system-2-link "$profiles/system"
plan=$nix/var/hkk-restore/host.json
cp "$efi_gen/hkk-restore/host.json" "$plan"
keys=$nix/var/secrets/secureboot/keys/db
mkdir -p "$keys"
openssl req -new -x509 -newkey rsa:2048 -nodes -subj /CN=test -days 1 \
  -keyout "$keys/db.key" -out "$keys/db.pem" 2>/dev/null

reject() {
  if "$@"; then echo "Unexpected success: $*" >&2; exit 1; fi
}
pi_part=/dev/disk/by-partuuid/$pi_id
esp=/dev/disk/by-partuuid/$efi_id
reject hkk-restore repair-boot "$top" "$pi_part"
hkk-restore repair-boot "$top" "$esp" --dry-run
hkk-restore repair-boot "$top" "$esp"
mount "$efi" /mnt/boot
entry=$(awk '/^default / {print $2}' /mnt/boot/loader/loader.conf)
[[ $entry == nixos-generation-2-*.efi ]]
sbverify --cert "$keys/db.pem" "/mnt/boot/EFI/Linux/$entry"
umount /mnt/boot

# Exercise the protected signing key flow. No legacy keys remain available.
vault=$nix/var/secrets/secureboot.luks
truncate -s 64M "$vault"
printf test | cryptsetup luksFormat --type luks2 --pbkdf pbkdf2 --pbkdf-force-iterations 10000 -q "$vault" -
printf test | cryptsetup open "$vault" testkeys -
mkfs.ext4 -q /dev/mapper/testkeys
mount /dev/mapper/testkeys /mnt/boot
mv "$keys" /mnt/boot/db
umount /mnt/boot
cryptsetup close testkeys
jq '.secureBootLuks=true' "$efi_gen/hkk-restore/host.json" > "$plan"
timeout 35 expect >&2 <<EOF
set timeout 15
spawn hkk-restore repair-boot $top $esp
expect {
  -re "Enter passphrase.*: " { after 500; send "test\\r" }
  timeout { exit 1 }
  eof { exit 1 }
}
expect {
  timeout { exit 1 }
  eof {}
}
exit [lindex [wait] 3]
EOF
mount "$efi" /mnt/boot
[[ -s /mnt/boot/EFI/Linux/$entry ]]
umount /mnt/boot
grep -q "$(cryptsetup luksUUID "$vault")" "$state"/.restores/*.json

# Wrong host plan and wrong GPT type must both fail before publication.
reject hkk-restore repair-boot "$top" "$pi_part" --generation 1
cp "$pi_gen/hkk-restore/host.json" "$plan"
reject hkk-restore repair-boot "$top" "$esp" --generation 1
mount "$pi" /mnt/boot
mkdir -p /mnt/boot/nixos/default
echo preserved > /mnt/boot/nixos/default/kernel.img
echo previous > /mnt/boot/config.txt
echo untouched > /mnt/boot/tryboot.txt
umount /mnt/boot
hkk-restore repair-boot "$top" "$pi_part" --generation 1 --dry-run
mount "$pi" /mnt/boot
[[ $(cat /mnt/boot/config.txt) == previous ]]
# A full firmware partition must leave the previous selection intact.
dd if=/dev/zero of=/mnt/boot/filler bs=1M status=none 2>/dev/null || true
umount /mnt/boot
reject hkk-restore repair-boot "$top" "$pi_part" --generation 1
[[ ! -e $state/.restore.json ]]
mount "$pi" /mnt/boot
[[ $(cat /mnt/boot/config.txt) == previous ]]
rm /mnt/boot/filler
umount /mnt/boot

# Simulate failure after the installer has run, before the journal is created.
dtb=$nix/store/${pi_gen##*/}/dtbs/broadcom/bcm2712-rpi-500.dtb
mv "$dtb" "$dtb.missing"
reject hkk-restore repair-boot "$top" "$pi_part" --generation 1
mv "$dtb.missing" "$dtb"
[[ ! -e $state/.restore.json ]]
hkk-restore repair-boot "$top" "$pi_part" --generation 1 --verify-store
[[ $(readlink "$profiles/system") == system-2-link ]]
mount "$pi" /mnt/boot
prefix=$(sed -n 's/^os_prefix=//p' /mnt/boot/config.txt)
[[ $prefix == nixos/hkk-*/ ]]
image=/mnt/boot/${prefix%/}
cmp "$image/kernel.img" "$pi_gen/kernel"
cmp "$image/initrd" "$pi_gen/initrd"
grep -Fx "quiet init=$pi_gen/init" "$image/cmdline.txt"
[[ $(cat /mnt/boot/nixos/default/kernel.img) == preserved ]]
[[ $(cat /mnt/boot/tryboot.txt) == untouched ]]
umount /mnt/boot

# Recreate a partial directory and a pending journal from the same repair.
record=$(grep -l "$pi_id" "$state"/.restores/*.json)
jq '.status="installing"' "$record" > "$state/.restore.json"
mv "$record" /tmp/completed.json
rid=$(jq -r .restore_id "$state/.restore.json")
mount "$pi" /mnt/boot
echo previous > /mnt/boot/config.txt
mv "$image" "/mnt/boot/.hkk-$rid.tmp"
echo truncated > "/mnt/boot/.hkk-$rid.tmp/kernel.img"
umount /mnt/boot
hkk-restore resume "$top"
mount "$pi" /mnt/boot
cmp "$image/kernel.img" "$pi_gen/kernel"
grep -Fx "os_prefix=$prefix" /mnt/boot/config.txt
umount /mnt/boot
# Repeat after config.txt has already been published.
jq '.status="installing"' "$record" > "$state/.restore.json"
mv "$record" /tmp/resumed.json
hkk-restore resume "$top"
[[ -s $record && ! -e $state/.restore.json ]]

# Stage both Snapper sources and restore the profile and both subvolumes.
id=$(uuidgen)
mkdir "$state/$id"
echo "{\"transaction_id\":\"$id\",\"status\":\"complete\",\"before\":{\"active_system\":\"$pi_gen\"},\"pre\":{\"root\":1,\"home\":1}}" > "$state/$id/transaction.json"
for c in root home; do
  dir=$top/@snapshots/1
  if [[ $c == home ]]; then dir=$top/@home_snapshots/1; fi
  mkdir "$dir"
  echo saved > "$top/@$c/value"
  btrfs subvolume snapshot -r "$top/@$c" "$dir/snapshot"
  echo current > "$top/@$c/value"
  cat > "$dir/info.xml" <<EOF
<snapshot><num>1</num><type>pre</type>
<userdata><key>transaction_id</key><value>$id</value></userdata>
<userdata><key>system</key><value>$pi_gen</value></userdata></snapshot>
EOF
done
umount "$top"
cryptsetup close testdisk
printf 'test\n' | hkk-restore open test --plan "$pi_gen/hkk-restore/host.json"
top=/mnt/hkk-restore/test
hkk-restore restore "$id" pre system --dry-run
hkk-restore restore "$id" pre combined
[[ $(findmnt -rn -M "$top" -o OPTIONS) == ro,* ]]
[[ $(cat "$top/@root/value") == saved && $(cat "$top/@home/value") == saved ]]
[[ $(readlink "$top/@nix/var/nix/profiles/system") == system-1-link ]]
jq -e '.status == "awaiting-boot" and .volumes.root.done and .volumes.home.done' \
  "$top/@nix/var/hkk-snapshots/.restore.json"
hkk-restore close
losetup -d "$loop"
