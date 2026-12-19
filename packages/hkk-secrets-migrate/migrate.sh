#!/usr/bin/env bash
set -euo pipefail
umask 077
unset PIN PASSWORD NEWPIN NEWPASSWORD

base=/nix/var/secrets
keys=@keys@
policy=@policy@
components=@components@
pcrlock="@systemd@/lib/systemd/systemd-pcrlock"
attach="@systemd@/bin/systemd-cryptsetup"
mapper=hkk-secrets-migrate
mapped=/dev/mapper/$mapper

die() {
    echo "ERROR: $*" >&2
    exit 1
}

usage="Usage: hkk-secrets-migrate age | secureboot | --all [--reset-policy]"
case ${1:-} in
    age|secureboot) requested=("$1") ;;
    --all) requested=(age secureboot) ;;
    --help|-h) echo "$usage"; exit 0 ;;
    *) die "$usage" ;;
esac
[[ $# == 1 || ( $# == 2 && $2 == --reset-policy ) ]] || die "$usage"
[[ $EUID -eq 0 && -t 0 ]] || die "Run as root from an interactive terminal."

exec 9>/run/lock/hkk-secrets-migrate.lock
flock -n 9 || die "Migration already running."
exec 8>/run/lock/hkk-disk-init.lock
flock -n 8 || die "Disk initialization in progress."

trusted_path() {
    local mode
    [[ -O $1 && $(realpath -e -- "$1") == "$1" ]] || die "Unsafe or missing path: $1"
    mode=$(stat -c %a "$1")
    (( (8#$mode & 0022) == 0 )) || die "Unsafe permissions: $1"
}

validate_keys() {
    local dir=$1 name cert key public expected bad
    [[ -d $dir ]] || die "Missing Secure Boot keys."
    bad=$(find "$dir" \( ! -type d ! -type f -o ! -uid 0 -o -perm /022 \) -print -quit)
    [[ -z $bad ]] || die "Unsafe Secure Boot entry: $bad"
    for name in db KEK PK; do
        cert="$dir/$name/$name.pem"
        key="$dir/$name/$name.key"
        [[ -s $cert ]] || die "Missing certificate: $cert"
        expected=$(openssl x509 -in "$cert" -pubkey -noout) || die "Invalid certificate: $cert"
        # PK and KEK private keys may be kept offline.
        if [[ $name == db || -e $key ]]; then
            [[ -s $key ]] || die "Missing key: $key"
            public=$(openssl pkey -in "$key" -passin pass: -pubout) || die "Invalid key: $key"
            [[ -n $public && $public == "$expected" ]] || die "Key mismatch: $name"
        fi
    done
}

verify_contents() {
    if [[ $name == age ]]; then
        [[ -f $target/age.key && ! -L $target/age.key ]] || die "Missing protected identity."
        cmp -s "$base/age.key" "$target/age.key" || die "Different age identity."
    else
        validate_keys "$target"
        diff -qr --no-dereference --exclude=lost+found "$keys" "$target" >/dev/null ||
            die "Secure Boot key store differs from the original."
    fi
}

trusted_path "$base"
pending=()
for name in "${requested[@]}"; do
    image=$base/$name.luks
    if [[ $name == age ]]; then
        active=sops-age
        point=$base/age
    else
        active=secureboot
        point=$keys
    fi
    if [[ -e /dev/mapper/$active ]] || mountpoint -q "$point"; then
        if [[ $1 == --all && -b /dev/mapper/$active &&
              $(findmnt -rn -M "$point" -o SOURCE) -ef /dev/mapper/$active ]]; then
            echo "$name already mounted, skipping."
            continue
        fi
        die "$name is in use. Refusing migration."
    fi
    if [[ $name == age ]]; then
        trusted_path "$base/age.key"
        [[ -f $base/age.key && -s $base/age.key ]] || die "Missing age.key."
        age-keygen -y "$base/age.key" >/dev/null || die "Invalid age identity."
    else
        trusted_path "${keys%/*}"
        trusted_path "$keys"
        validate_keys "$keys"
    fi
    if [[ -e $image || -L $image ]]; then
        trusted_path "$image"
        [[ -f $image && $(stat -c %h "$image") == 1 ]] || die "Invalid image: $image"
        cryptsetup isLuks --type luks2 "$image" || die "Invalid LUKS2 image: $image"
        [[ -z $(losetup -j "$image") ]] || die "Image in use: $image"
    fi
    pending+=("$name")
done
(( ${#pending[@]} )) || exit 0
[[ ! -e $mapped ]] || die "Migration mapper already exists."

systemd-analyze condition 'ConditionSecurity=uefi-secureboot' >/dev/null ||
    die "Secure Boot is not enabled."
"$pcrlock" is-supported || die "TPM does not support PCR locking."
[[ -d /etc/pcrlock.d ]] || die "Measured Boot components are missing."
pcr_args=( @pcrs@ )
(( ${#pcr_args[@]} )) || die "No PCRs configured."
policy_args=(
    "--components=/etc/pcrlock.d" "--components=$components"
    "--policy=$policy" "--location=770" "--strict=yes" "${pcr_args[@]}"
)

# Never replace a shared policy while another key store depends on it.
if [[ ! -s $policy || ${2:-} == --reset-policy ]]; then
    for other in "$base"/*.luks "$base"/*.luks.pending; do
        [[ ! -e $other ]] || die "Existing $other may depend on the policy. Recover TPM separately."
    done
    if [[ -s $policy ]]; then
        echo "WARNING: Resetting the policy invalidates its TPM enrollments."
        read -r -p "Type RESET to continue: " confirmation
        [[ $confirmation == RESET ]] || die "Cancelled."
    fi
    unshare --mount --propagation private "$BASH" @measure@ "$components" "$pcrlock" lock
    "$pcrlock" "${policy_args[@]}" predict
    if [[ -s $policy ]]; then
        "$pcrlock" --policy="$policy" remove-policy
    fi
    echo "Set your TPM Recovery PIN."
    "$pcrlock" "${policy_args[@]}" --recovery-pin=query make-policy
else
    "$pcrlock" "${policy_args[@]}" predict
fi
[[ -s $policy ]] || die "TPM policy is missing."

close_store() {
    if mountpoint -q "$target"; then
        umount "$target" || return 1
    fi
    if cryptsetup status "$mapper" >/dev/null 2>&1; then
        cryptsetup close "$mapper" || return 1
    fi
}

cleanup() {
    close_store || return 1
    rm -f -- "$volume"
    rmdir "$target" "$work"
}

unlock_tpm() {
    "$attach" attach "$mapper" "$volume" none \
        "tpm2-device=auto,tpm2-pcrlock=$policy,headless=yes,password-cache=no"
}

check_store() {
    mount -t ext4 -o ro,noload,nosuid,nodev,noexec "$mapped" "$target"
    verify_contents
    close_store
}

migrate() (
    local name=$1 image=$base/$1.luks work target volume existing=false
    work=$(mktemp -d "$base/.secrets-migrate.XXXXXXXX")
    target=$work/mount
    volume=$work/$name.luks
    mkdir "$target"
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP

    if [[ -f $image ]]; then
        # Only re-enroll a private copy after verifying its contents and password.
        existing=true
        cp --reflink=auto -- "$image" "$volume"
        chmod 0600 "$volume"
        echo "Verify the recovery password for $name.luks."
        cryptsetup open --readonly --disable-external-tokens --key-slot 0 "$volume" "$mapper"
        check_store
    else
        truncate -s 64M "$volume"
        echo "Set a separate LUKS recovery password for $name.luks."
        cryptsetup luksFormat --type luks2 --verify-passphrase "$volume"
    fi

    echo "Enter the recovery password to enroll TPM2 for $name.luks."
    systemd-cryptenroll --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs= \
        --tpm2-pcrlock="$policy" "$volume"

    if [[ $existing == false ]]; then
        unlock_tpm
        mkfs.ext4 -q -L "hkk-$name" "$mapped"
        mount -t ext4 -o nosuid,nodev,noexec "$mapped" "$target"
        mountpoint -q "$target" || die "Key store is not mounted."
        if [[ $name == age ]]; then
            install -m 0400 "$base/age.key" "$target/age.key"
        else
            cp -a -- "$keys/." "$target/"
            find "$target" -type f -name '*.key' -exec chmod 0400 {} +
        fi
        chmod 0700 "$target"
        sync -f "$target"
        close_store
    fi

    unlock_tpm
    check_store
    sync -f "$volume"
    if [[ $existing == true ]]; then
        mv -T -- "$volume" "$image"
    else
        ln -T -- "$volume" "$image"
    fi
    sync -f "$base"
    echo "$name.luks verified after TPM unlock. Original files preserved."
)

for name in "${pending[@]}"; do
    migrate "$name"
    if [[ $name == age ]]; then
        echo "Enable hkk.sops.tpm.enable and reboot."
    else
        echo "Enable hkk.secureBoot.tpm.enable and reboot."
        echo "The mount will hide the original files in $keys."
    fi
done
echo "After checking the new mounts and offline backups, remove the original plaintext secrets."
