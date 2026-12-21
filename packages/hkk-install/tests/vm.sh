#!/usr/bin/env bash
set -euo pipefail

fixture=$1
cp -R "$fixture/origin" /tmp/origin
cp -R "$fixture/source" /tmp/source
chmod -R u+w /tmp/origin
git config --global url.file:///tmp/origin.insteadOf https://github.com/Regeneric/nixos.git
export GIT_ALLOW_PROTOCOL=file
[[ -b /dev/vdb ]]
before=$(sha256sum /dev/vdb)

run_preflight() {
  printf '%s\n' "$fixture/key" | timeout 60 script -qec 'hkk-install hkk-vm --dry-run' /dev/null
}

cd /tmp/origin
run_preflight | tee /tmp/local.log >&2
grep -q 'Reading Git history from the local repository' /tmp/local.log
grep -q 'Preflight complete' /tmp/local.log
cd /tmp
git -C origin -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -qm newer
run_preflight | tee /tmp/remote.log >&2
grep -q 'Fetching master history from GitHub' /tmp/remote.log
grep -q "Verified master at $(cat "$fixture/revision")" /tmp/remote.log
grep -q 'Preflight complete' /tmp/remote.log

# A wrong confirmation must terminate the non-preview path before Disko.
if printf '%s\n' "$fixture/key" 'ERASE hkk-tp' | timeout 30 script -qec 'hkk-install hkk-vm' /dev/null > /tmp/cancel.log; then
  exit 1
fi
grep -q 'ERROR: Cancelled' /tmp/cancel.log
mkdir -p /mnt
mount -t tmpfs tmpfs /mnt
if run_preflight > /tmp/busy.log; then exit 1; fi
umount /mnt
grep -q 'Unmount /mnt' /tmp/busy.log

if hkk-install hkk-vm --unexpected; then exit 1; fi
if hkk-install hkk-pi --dry-run; then exit 1; fi
if hkk-install hkk-rescue; then exit 1; fi
git -C origin checkout --orphan replacement
git -C origin -c user.name=Test -c user.email=test@example.invalid commit -qm replacement
git -C origin branch -f master replacement
if run_preflight > /tmp/invalid.log; then
  echo 'Expected mismatch after history replacement' >&2
  exit 1
fi
grep -q 'not in the selected master history' /tmp/invalid.log
[[ $(sha256sum /dev/vdb) == "$before" ]]
