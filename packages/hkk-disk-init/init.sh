#!/usr/bin/env bash
set -euo pipefail
umask 077

plan="@plan@"
policy="@pcrlockPolicy@"
pcrlock="@systemd@/lib/systemd/systemd-pcrlock"
attach="@systemd@/bin/systemd-cryptsetup"
mapper="hkk-disk-init"
mapped="/dev/mapper/$mapper"

die() {
    echo "ERROR: $*" >&2
    exit 1
}

usage="Usage: hkk-disk-init --list | --init | --verify | --add DISK | --remove DISK"
case "${1:-}" in
    --list)
        [[ $# -eq 1 ]] || die "$usage"
        jq -er '.[].devices[] | [.disk, .name, .device, .keyFile] | @tsv' "$plan"
        exit 0
        ;;
    --init|--verify) [[ $# -eq 1 ]] || die "$usage" ;;
    --add|--remove)  [[ $# -eq 2 && -n "$2" ]] || die "$usage" ;;
    *) die "$usage" ;;
esac

[[ $EUID -eq 0 ]] || die "Run as root."
[[ $1 == --verify || -t 0 ]] || die "Run from an interactive terminal."
unset PIN PASSWORD

exec 9>/run/lock/hkk-disk-init.lock
flock -n 9 || die "Initialization already running."

[[ -f "$policy" && -s "$policy" ]] || die "Missing PCR policy."

systemd-analyze condition 'ConditionSecurity=uefi-secureboot' >/dev/null \
    || die "Secure Boot is not enabled."
"$pcrlock" is-supported >/dev/null || die "TPM2 PCR locking is unavailable."

# Keep temporary mounts and key store remounts local to this process.
manager() {
    unshare --mount --propagation private -- \
        "@python@" -I "@manager@" "$plan" "$policy" "$attach" "$@"
}

if [[ $1 != --init ]]; then
    manager "$@"
    exit 0
fi

close_store() {
    if mountpoint -q "$target"; then
        umount "$target" || return 1
    fi
    if [[ $opened == true ]]; then
        cryptsetup close "$mapper" || return 1
        opened=false
    fi
}

cleanup() {
    if ! close_store; then
        echo "Cleanup failed. Check $target and $mapped." >&2
        return 1
    fi
    rm -f -- "$work/new.luks"
    rmdir "$target" "$work"
}

unlock_tpm() {
    "$attach" attach "$mapper" "$1" none \
        "tpm2-device=auto,tpm2-pcrlock=$policy,headless=yes,password-cache=no"
    opened=true
}

test_key() {
    cryptsetup open --type luks2 --test-passphrase --disable-external-tokens \
        --key-file "$2" "$1"
}

# Each image has its own recovery password, durable checkpoint and cleanup.
initialize() (
    local store image pending base work target opened volume manifest
    local name device uuid key status
    local -A paths=() uuids=()
    local -a names=()

    store=$(jq -er .name <<< "$1")
    image=$(jq -er .image <<< "$1")
    base=${image%/*}
    pending="$image.pending"
    [[ ! -e "$image" && ! -L "$image" ]] || die "$image already exists."
    [[ ! -e "$mapped" && ! -e /dev/mapper/$store ]] || die "Key store mapper already active."

    manifest=$(jq -er '.volumes | sort_by(.name)[] | [.name, .device, .uuid] | @tsv' <<< "$1")
    while IFS=$'\t' read -r name device uuid; do
        names+=("$name")
        paths[$name]=$device
        uuids[$name]=$uuid
        printf '%s  %s  %s\n' "$name" "$device" "$uuid"
    done <<< "$manifest"

    work=$(mktemp -d "$base/.hkk-disk-init.XXXXXXXX")
    target="$work/mount"
    opened=false
    mkdir "$target"
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP

    if [[ -e "$pending" || -L "$pending" ]]; then
        [[ -f "$pending" && ! -L "$pending" && -O "$pending" ]] \
            || die "Invalid pending image."
        echo "Resuming initialization from $pending."
    else
        # Format only a new private image. Never format a configured disk.
        volume="$work/new.luks"
        truncate -s 64M "$volume"
        echo "Set a separate recovery password for ${image##*/}."
        cryptsetup luksFormat --type luks2 --verify-passphrase "$volume"

        echo "Enter the new recovery password to enroll TPM2."
        systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs= \
            --tpm2-pcrlock="$policy" "$volume"

        unlock_tpm "$volume"
        mkfs.ext4 -q -L "hkk-${store:0:12}" "$mapped"
        mount -t ext4 -o nodev,nosuid,noexec "$mapped" "$target"
        mountpoint -q "$target" || die "Key store is not mounted."
        chmod 0700 "$target"

        printf '%s\n' "$manifest" > "$target/volumes.tsv"
        for name in "${names[@]}"; do
            head -c 64 /dev/urandom > "$target/$name.key"
            chmod 0400 "$target/$name.key"
        done

        sync -f "$target"
        close_store
        sync -f "$volume"
        ln -T "$volume" "$pending"
        sync -f "$base"
    fi

    # Reopen the durable image before modifying any device keyslot.
    unlock_tpm "$pending"
    mount -t ext4 -o ro,nodev,nosuid,noexec "$mapped" "$target"
    mountpoint -q "$target" || die "Pending key store is not mounted."
    [[ -f "$target/volumes.tsv" && ! -L "$target/volumes.tsv" ]] \
        || die "Missing volume manifest."
    [[ $(<"$target/volumes.tsv") == "$manifest" ]] \
        || die "The pending image belongs to a different set of volumes."

    for name in "${names[@]}"; do
        key="$target/$name.key"
        [[ -f "$key" && ! -L "$key" && $(stat -c %s "$key") == 64 ]] \
            || die "Invalid key for $name."
    done

    for name in "${names[@]}"; do
        device=${paths[$name]}
        key="$target/$name.key"
        [[ $(cryptsetup luksUUID "$device") == "${uuids[$name]}" ]] \
            || die "Device changed: $device"

        if test_key "$device" "$key" 2>/dev/null; then
            echo "$name already accepts its key."
            continue
        else
            status=$?
            [[ $status -eq 2 ]] || die "Cannot test the key for $name (exit $status)."
        fi

        echo "Enter an existing LUKS password for $name ($device)."
        cryptsetup luksAddKey --type luks2 --new-keyfile "$key" "$device" \
            || die "Could not add the key for $name. Run --init again to resume."
        test_key "$device" "$key" || die "Key verification failed for $name."
        echo "$name verified."
    done

    close_store
    sync -f "$pending"
    ln -T "$pending" "$image"
    sync -f "$base"
    rm -- "$pending"
    sync -f "$base"

    echo "All keys verified. Installed $image."
)

# Validate every store and verify existing keys before enrolling any new ones.
todo=$(manager --init)
if [[ -z "$todo" ]]; then
    echo "All configured key stores already exist and have been verified."
    exit 0
fi
mapfile -t stores <<< "$todo"
for entry in "${stores[@]}"; do
    initialize "$entry"
done
