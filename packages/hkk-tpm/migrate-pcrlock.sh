set -euo pipefail
umask 077

root=$1
shift
base=${root%/*}
old=/var/lib/pcrlock.d
policy=/var/lib/systemd/pcrlock.json

fail() {
    echo "PCRLock migration: $*" >&2
    exit 1
}

trusted_dir() {
    local mode
    [[ -d $1 && -O $1 && $(realpath -e -- "$1") == "$1" ]] ||
        fail "Unsafe directory: $1"
    mode=$(stat -c %a -- "$1")
    (( (8#$mode & 0022) == 0 )) || fail "Writable by other users: $1"
}

check_components() {
    local bad first
    trusted_dir "$1"
    bad=$(find "$1" \( ! -type d ! -type f -o ! -uid 0 -o -perm /022 \) -print -quit)
    [[ -z $bad ]] || fail "Unsafe component: $bad"
    first=$(find "$1" -name '*.pcrlock' -type f -size +0c -print -quit)
    [[ -n $first ]] || fail "Missing measurements in $1"
}

check_policy() {
    local mode
    [[ -f $1 && -O $1 && ! -L $1 && $(stat -c %h "$1") == 1 ]] ||
        fail "Unsafe or missing policy: $1"
    mode=$(stat -c %a "$1")
    (( (8#$mode & 0022) == 0 )) || fail "Writable by other users: $1"
    jq -es 'length == 1 and (.[0] | type == "object" and
        (.nvIndex | type == "number" and . > 0) and
        (.nvHandle | type == "string" and length > 0) and
        (.nvPublic | type == "string" and length > 0) and
        (.pcrValues | type == "array" and length > 0))' "$1" >/dev/null ||
        fail "Invalid policy: $1"
}

[[ $EUID == 0 ]] || fail "Run as root."
if [[ ! -e $base && ! -L $base ]]; then
    mkdir -m 0700 -- "$base"
fi
trusted_dir "$base"
exec 9<"$base"
flock -n 9 || fail "Migration already in progress."

# Once published, the new state is authoritative, even after a root rollback.
if [[ -e $root || -L $root ]]; then
    trusted_dir "$root"
    trusted_dir "$root/pcrlock.d"
    if [[ -e $root/pcrlock.json || -L $root/pcrlock.json ]]; then
        check_policy "$root/pcrlock.json"
        check_components "$root/pcrlock.d"
        exit 0
    fi
    [[ ! -e $policy && ! -L $policy ]] || fail "Incomplete destination: $root"
fi

if [[ -e $policy || -L $policy ]]; then
    trusted_dir "${policy%/*}"
    check_policy "$policy"
    check_components "$old"
else
    # A fresh installation has no TPM policy until hkk-secrets-migrate.
    for image in "$@" "$base"/*.luks "$base"/*.luks.pending; do
        [[ ! -e $image && ! -L $image ]] || fail "Missing policy for existing $image"
    done
    [[ ! -d $root ]] || exit 0
fi

stage=$(mktemp -d "$base/.pcrlock.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
mkdir -m 0700 "$stage/pcrlock.d"
if [[ -f $policy ]]; then
    cp -a -- "$old/." "$stage/pcrlock.d/"
    chmod 0700 "$stage/pcrlock.d"
    install -m 0600 -- "$policy" "$stage/pcrlock.json"
    check_policy "$stage/pcrlock.json"
    check_components "$stage/pcrlock.d"
    cmp -s -- "$policy" "$stage/pcrlock.json" || fail "Policy copy differs"
    diff -qr --no-dereference -- "$old" "$stage/pcrlock.d" >/dev/null ||
        fail "Component copy differs"
fi
sync -f "$stage"
mv -T --no-clobber -- "$stage" "$root"
[[ ! -e $stage ]] || fail "Destination appeared during migration"
trap - EXIT
sync -f "$base"
echo "PCRLock state ready in $root. Legacy files left intact."
