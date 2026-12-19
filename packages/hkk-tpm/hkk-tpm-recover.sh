#!/usr/bin/env bash
set -euo pipefail

umask 077
unset PIN
export LC_ALL=C

die() {
    echo "ERROR: $*" >&2
    exit 1
}

(( EUID == 0 )) || die "Run as root."

dir=/etc/hkk-tpm-recovery
base=/etc/systemd/system.control

drop=$base/systemd-pcrlock-.service.d/90-hkk-recovery.conf

bundle=/var/lib/hkk-tpm-bootstrap-v2

unit=hkk-tpm-resume.service
link=$base/multi-user.target.wants/$unit

profile=/nix/var/nix/profiles/system
vars=/sys/firmware/efi/efivars

policy=@policy@
keys=@keys@
esp=@esp@
components=@components@
plan=@plan@

common=( @policyArgs@ )
full=( "${common[@]}" @pcrArgs@ )

mode=${1:-run}

install -d -m 0700 "$dir"

exec 9>"$dir/lock"

flock -n 9 || die "Recovery busy."

cleanup() {
    if [[ -L $base/$unit && $(readlink "$base/$unit") == "$bundle/$unit" ]]; then
        rm -f "$link" "$base/$unit"
    fi

    rm -f "$dir/pending" "$dir/used" "$dir/new" "$drop"

    systemctl daemon-reload
}

case "$mode" in
    --cancel)
        cleanup
        exit 0
        ;;

    --resume)
        mv -T "$dir/pending" "$dir/used"
        ;;

    run|--check|--bootstrap|--firmware)
        [[ -t 0 && ! -e $dir/pending && ! -e $dir/used ]] \
            || die "TTY required or unfinished recovery."
        ;;

    *)
        die "Invalid mode."
        ;;
esac

[[ -s $policy ]] || die "Missing PCR policy."

@pcrlock@ is-supported

boot=$(cat /proc/sys/kernel/random/boot_id)
target=$(readlink -e "$profile")

[[ $(basename "$(readlink "$profile")") =~ ^system-([0-9]+)-link$ ]] \
    || die "Invalid profile."

gen=${BASH_REMATCH[1]}

entry=$(bootctl list --json=short | jq -er \
    --arg p "^nixos-generation-$gen-[A-Za-z0-9]+[.]efi$" '
    [.[].id | select(test($p))] |
    if length == 1 then
        .[0]
    else
        error("Ambiguous EFI entry")
    end
')

efi=$esp/EFI/Linux/$entry

byte() {
    od -An -tu1 -j4 -N1 "$1" | tr -d ' '
}

hex() {
    od -An -v -tx1 | tr -d ' \n'
}

echo "Checking Secure Boot..."

[[ $(byte "$vars"/SecureBoot-*) == 1 && $(byte "$vars"/SetupMode-*) == 0 ]] \
    || die "Secure Boot inactive."

# Keep stdin available for interactive password checks. Only boot containers
# participate in recovery. On-demand stores have their own verification path.
containers=()
required_ids=()
warnings=0

warn() {
    echo "WARNING: $*" >&2
    warnings=$((warnings + 1))
}

check_containers() {
    local records spec name image mountpoint optional uuid
    records=$(jq -c '.[]' "$plan")
    while IFS= read -r spec; do
        [[ -n $spec ]] || continue
        name=$(jq -er .name <<< "$spec")
        if jq -e .onDemand <<< "$spec" >/dev/null; then
            echo "$name: on demand, skipped."
            continue
        fi

        image=$(jq -er .image <<< "$spec")
        mountpoint=$(jq -er .mountpoint <<< "$spec")
        optional=$(jq -r .optional <<< "$spec")

        if [[ ! -f $image || -L $image ]] || ! cryptsetup isLuks --type luks2 "$image"; then
            [[ $optional == true ]] || die "$name: missing or invalid LUKS2 image: $image"
            warn "$name: optional LUKS2 image unavailable: $image"
            continue
        fi

        if [[ $mountpoint == "$keys" ]]; then
            findmnt -rn --mountpoint "$keys" --source "/dev/mapper/$name" >/dev/null \
                || die "$name: expected the Secure Boot key store mounted at $keys."
        fi

        if [[ $optional == false ]]; then
            uuid=$(cryptsetup luksUUID "$image")
            required_ids+=("$uuid")
        fi
        containers+=("$spec")
        echo "$name: LUKS2 image available."
    done <<< "$records"
}

check_containers

echo "Checking enrolled certificates..."

for k in PK KEK db; do
    [[ -s $keys/$k/$k.pem ]] || die "Missing Secure Boot certificate: $keys/$k/$k.pem"
    der=$(openssl x509 -in "$keys/$k/$k.pem" -outform DER | hex)
    db=$(hex < "$vars"/"$k"-*)

    [[ -n $der && $db == *"$der"* ]] \
        || die "Missing enrolled $k certificate."
done

echo "Verifying EFI signature..."

sbverify --cert "$keys/db/db.pem" "$efi"

records=/nix/var/hkk-snapshots
tx=none

shopt -s nullglob

files=("$records"/*/transaction.json)

if (( ${#files[@]} )); then
    tx=$(jq -ser --arg t "$target" '
        map(select(
            .status == "failed"
            and .action == "switch"
            and .failed_phase == "activating"
            and .target_system == $t
        )) |
        if length == 0 then
            "none"
        elif length == 1 then
            .[0].transaction_id
        else
            error("Ambiguous transaction")
        end
    ' "${files[@]}")
fi

[[ $tx == none || $tx =~ ^[0-9a-f-]{36}$ ]] \
    || die "Invalid transaction."

echo "Generation: $gen"
echo "Boot entry: $entry"
echo "Transaction: $tx"

fingerprint() {
    {
        printf '%s\n' "$target" "$entry" "$tx" "${required_ids[@]}"

        sha256sum \
            "$plan" \
            "$efi" \
            "$policy" \
            /sys/class/tpm/tpm0/pcr-sha256/{0,1,7}

        find -L /etc/pcrlock.d "$components" -type f -print0 |
            sort -z |
            xargs -0 -r sha256sum

    } | sha256sum | cut -d' ' -f1
}

# A switch can change the active system without changing the booted EFI entry.
boot_matches() {
    local selected
    local -a entries=("$vars"/LoaderEntrySelected-*)
    [[ $(readlink -e /run/booted-system) == "$target" &&
       $(readlink -e /run/current-system) == "$target" &&
       ${#entries[@]} == 1 ]] || return 1
    selected=$(tail -c +5 "${entries[0]}" | tr -d '\000') || return 1
    [[ ${selected,,} == "${entry,,}" ]]
}

if [[ $mode == --check ]]; then
    echo "Checking firmware measurements..."

    @pcrlock@ "${common[@]}" --pcr=0 --pcr=1 --pcr=7 predict

    echo "Recovery fingerprint:"

    fingerprint

    echo "Checking bootloader measurements..."

    if ! @pcrlock@ "${common[@]}" --pcr=4 predict; then
        echo "PCR 4 prediction failed. Recovery requires a fresh boot."
        exit 4
    fi
    if ! boot_matches; then
        echo "Recovery requires a fresh boot into $entry."
        exit 4
    fi

    echo "Required checks passed. Warnings: $warnings."

    exit 0
fi

if [[ $mode != --resume ]]; then
    for spec in "${containers[@]}"; do
        if jq -e .optional <<< "$spec" >/dev/null; then continue; fi
        name=$(jq -er .name <<< "$spec")
        image=$(jq -er .image <<< "$spec")
        echo "Verify the recovery password for $name ($image)."
        cryptsetup open --type luks2 --test-passphrase --disable-external-tokens \
            --key-slot 0 "$image" || die "$name: recovery password verification failed."
    done
fi

if [[ $mode == --resume ]]; then
    echo "Resuming TPM recovery..."

    state=$(systemd-creds decrypt \
        --name=hkk-recovery \
        "$dir/used" -)

    read -r old digest <<< "$state"

    [[ $old != "$boot" && $digest == "$(fingerprint)" ]] \
        || die "State mismatch."

    boot_matches || die "Wrong generation or EFI entry. Expected $entry."

elif [[ $mode == --firmware ]]; then
    echo "Explicit firmware recovery requested."

    boot_matches || die "Boot the active profile using $entry first."
    [[ -d $components && ! -L $components ]] || die "Invalid PCRLock component directory."

    @pcrlock@ "${common[@]}" --pcr=4 predict

    read -r -p "Trust current firmware and Secure Boot variables? Type TRUST: " answer

    [[ $answer == TRUST ]] || exit 1

    stage=$(mktemp -d "${components%/*}/hkk-firmware.XXXXXX")

    cp -a "$components/." "$stage/"
    unshare --mount --propagation private "$BASH" @measure@ "$stage" @pcrlock@ lock

    # shellcheck disable=SC2016
    unshare --mount --propagation private "$BASH" -eu -c '
        mount --bind "$1" "$2"

        shift 2

        @pcrlock@ "$@" predict

        @pcrlock@ "$@" --force --recovery-pin=query make-policy
    ' bash "$stage" "$components" "${full[@]}"

    mv -T --exchange "$stage" "$components"

    echo "Previous components: $stage"

else
    echo "Checking firmware measurements..."

    @pcrlock@ "${common[@]}" --pcr=0 --pcr=1 --pcr=7 predict

    echo "Checking bootloader measurements..."

    if ! @pcrlock@ "${common[@]}" --pcr=4 predict || ! boot_matches; then
        echo "A fresh boot is required."

        read -r -p "Reboot and recover? [y/N] " answer

        [[ $answer == [yY] ]] || exit 1

        digest=$(fingerprint)

        printf '%s %s\n' "$boot" "$digest" |
            systemd-creds encrypt \
                --with-key=host \
                --name=hkk-recovery \
                --not-after=+30min \
                - "$dir/new"

        if [[ $mode == --bootstrap ]]; then
            echo "Installing temporary recovery service..."

            [[ -f $bundle/$unit ]] \
                || die "Missing recovery bundle."

            mkdir -p "$base/multi-user.target.wants"

            ln -s "$bundle/$unit" "$base/$unit"
            ln -s "../$unit" "$link"
        fi

        echo "Installing temporary PCR protection guards..."

        mkdir -p "${drop%/*}"

        printf '[Unit]\nConditionPathExists=!%s/pending\nConditionPathExists=!%s/used\n' \
            "$dir" "$dir" > "$drop"

        systemctl daemon-reload

        [[ " $(systemctl show multi-user.target -p Wants --value) " == *" $unit "* ]] \
            || die "Resume disabled."

        [[ $(systemctl show "$unit" -p LoadState --value) == loaded ]] \
            || die "Unit unavailable."

        for u in firmware-code firmware-config secureboot-policy secureboot-authority make-policy; do
            [[ $(systemctl show "systemd-pcrlock-$u.service" -p DropInPaths --value) == *"$drop"* ]] \
                || die "Missing guard for $u."
        done

        mv "$dir/new" "$dir/pending"

        sync

        echo "Rebooting into recovery generation..."

        systemctl reboot --boot-loader-entry="$entry"

        exit 0
    fi

    read -r -p "Recover now? [y/N] " answer

    [[ $answer == [yY] ]] || exit 1
fi

boot_matches || die "Generation or EFI entry changed during recovery."
echo "Validating complete PCR protection..."

@pcrlock@ "${full[@]}" predict

if [[ $mode != --firmware ]]; then
    echo "Recovering TPM policy..."

    if ! @pcrlock@ "${full[@]}" make-policy; then
        echo "TPM Recovery PIN required."

        @pcrlock@ "${full[@]}" --recovery-pin=query make-policy
    fi
fi

# Probe one image at a time without mounting it or reusing its boot mapping.
close_probe() {
    if [[ -e /dev/mapper/$mapper ]]; then
        @crypt@ detach "$mapper" || die "Cannot close test mapping: $mapper"
    fi
}

for spec in "${containers[@]}"; do
    name=$(jq -er .name <<< "$spec")
    image=$(jq -er .image <<< "$spec")
    echo "$name: verifying automatic TPM unlock..."

    mapper=hkk-test-$(cat /proc/sys/kernel/random/uuid)
    [[ ! -e /dev/mapper/$mapper ]] || die "Test mapping already exists: $mapper"
    trap close_probe EXIT
    if @crypt@ attach "$mapper" "$image" none \
        "readonly,tpm2-device=auto,tpm2-pcrlock=$policy,headless=yes,password-cache=no"; then
        @crypt@ detach "$mapper" || die "Cannot close test mapping: $mapper"
        echo "$name: TPM unlock verified."
    elif jq -e .optional <<< "$spec" >/dev/null; then
        close_probe
        warn "$name: optional TPM unlock failed."
    else
        die "$name: TPM unlock failed."
    fi
    trap - EXIT
done

if [[ $tx != none ]]; then
    echo "Finishing transaction $tx..."

    /run/current-system/sw/bin/hkk-rebuild recover "$tx" finish
fi

cleanup

echo "TPM recovery complete. Warnings: $warnings."
