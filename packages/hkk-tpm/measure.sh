#!/usr/bin/env bash
set -euo pipefail

# Called in a private mount namespace. systemd's firmware verbs use fixed
# output paths, including two separate files for each firmware component.
components=$1
pcrlock=$2
action=$3
if [[ $components != /var/lib/pcrlock.d ]]; then
    [[ -d $components && ! -L $components && ! -L /var/lib/pcrlock.d ]]
    mount --bind --mkdir "$components" /var/lib/pcrlock.d
fi

case $action in
    lock)
        for part in firmware-code firmware-config secureboot-policy secureboot-authority; do
            "$pcrlock" "lock-$part"
        done
        ;;
    unlock-firmware-config) "$pcrlock" "$action" ;;
    *) exit 1 ;;
esac
