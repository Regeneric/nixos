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
image=/nix/var/secrets/age.luks
vars=/sys/firmware/efi/efivars

policy=@policy@
keys=@keys@
esp=@esp@
components=@components@
age=@age@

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

echo "Checking enrolled certificates..."

for k in PK KEK db; do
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
        printf '%s\n' "$target" "$entry" "$tx" "$age"

        sha256sum \
            "$efi" \
            "$policy" \
            /sys/class/tpm/tpm0/pcr-sha256/{0,1,7}

        find -L /etc/pcrlock.d "$components" -type f -print0 |
            sort -z |
            xargs -0 -r sha256sum

    } | sha256sum | cut -d' ' -f1
}

if [[ $mode == --check ]]; then
    (( ! age )) || [[ -s $image ]] \
        || die "Missing age.luks."

    echo "Checking firmware measurements..."

    @pcrlock@ "${common[@]}" --pcr=0 --pcr=1 --pcr=7 predict

    echo "Recovery fingerprint:"

    fingerprint

    echo "Checking bootloader measurements..."

    if ! @pcrlock@ "${common[@]}" --pcr=4 predict; then
        echo "PCR 4 prediction failed. Recovery requires a fresh boot."
        exit 4
    fi

    echo "All checks passed."

    exit 0
fi

if (( age )); then
    [[ -s $image ]] || die "Missing age.luks."

    if [[ $mode != --resume ]]; then
        echo "Verify the age.luks recovery password."

        cryptsetup open \
            --test-passphrase \
            --key-slot 0 \
            "$image"
    fi
fi

if [[ $mode == --resume ]]; then
    echo "Resuming TPM recovery..."

    state=$(systemd-creds decrypt \
        --name=hkk-recovery \
        "$dir/used" -)

    read -r old digest <<< "$state"

    [[ $old != "$boot" && $digest == "$(fingerprint)" ]] \
        || die "State mismatch."

    [[ $(readlink -e /run/booted-system) == "$target" && $(readlink -e /run/current-system) == "$target" ]] \
        || die "Wrong generation."

    selected=$(tail -c +5 "$vars"/LoaderEntrySelected-* | tr -d '\000')

    [[ ${selected,,} == "${entry,,}" ]] \
        || die "Wrong EFI entry."

elif [[ $mode == --firmware ]]; then
    echo "Explicit firmware recovery requested."

    selected=$(tail -c +5 "$vars"/LoaderEntrySelected-* | tr -d '\000')

    [[ ${selected,,} == "${entry,,}" ]] \
        || die "Wrong EFI entry."

    [[ $components == /var/lib/pcrlock.d && $(readlink -e /run/booted-system) == "$target" && $(readlink -e /run/current-system) == "$target" ]] \
        || die "Boot the active profile first."

    @pcrlock@ "${common[@]}" --pcr=4 predict

    read -r -p "Trust current firmware and Secure Boot variables? Type TRUST: " answer

    [[ $answer == TRUST ]] || exit 1

    stage=$(mktemp -d /var/lib/hkk-firmware.XXXXXX)

    cp -a "$components/." "$stage/"

    # shellcheck disable=SC2016
    unshare --mount --propagation private "$BASH" -eu -c '
        mount --bind "$1" "$2"

        shift 2

        for part in firmware-code firmware-config secureboot-policy secureboot-authority; do
            @pcrlock@ "lock-$part"
        done

        @pcrlock@ "$@" predict

        @pcrlock@ "$@" --force --recovery-pin=query make-policy
    ' bash "$stage" "$components" "${full[@]}"

    mv -T --exchange "$stage" "$components"

    echo "Previous components: $stage"

else
    echo "Checking firmware measurements..."

    @pcrlock@ "${common[@]}" --pcr=0 --pcr=1 --pcr=7 predict

    echo "Checking bootloader measurements..."

    if ! @pcrlock@ "${common[@]}" --pcr=4 predict || [[ $(readlink -e /run/current-system) != "$target" ]]; then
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

echo "Validating complete PCR protection..."

@pcrlock@ "${full[@]}" predict

if [[ $mode != --firmware ]]; then
    echo "Recovering TPM policy..."

    if ! @pcrlock@ "${full[@]}" make-policy; then
        echo "TPM Recovery PIN required."

        @pcrlock@ "${full[@]}" --recovery-pin=query make-policy
    fi
fi

if (( age )); then
    echo "Verifying automatic TPM unlock..."

    mapper=hkk-test-$$

    @crypt@ attach \
        "$mapper" "$image" none \
        "readonly,tpm2-device=auto,tpm2-pcrlock=$policy,headless=yes,password-cache=no"

    @crypt@ detach "$mapper"

    echo "TPM unlock verified."
fi

if [[ $tx != none ]]; then
    echo "Finishing transaction $tx..."

    /run/current-system/sw/bin/hkk-rebuild recover "$tx" finish
fi

cleanup

echo "TPM recovery complete."
