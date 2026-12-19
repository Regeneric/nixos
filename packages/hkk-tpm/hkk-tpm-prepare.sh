#!/usr/bin/env bash
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Run as root."; exit 1; }

unshare --mount --propagation private "$BASH" @measure@ @components@ @pcrlock@ unlock-firmware-config

@pcrlock@ @policyArgs@ @preparePcrArgs@ make-policy

echo "TPM prepared for UEFI configuration changes."
echo "Full PCR protection will be restored on next boot."
