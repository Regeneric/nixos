set -Eeuo pipefail
shopt -s inherit_errexit nullglob
umask 077
export LC_ALL=C

fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
valid_id() { [[ $1 =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]]; }

scriptDir=$(dirname -- "$(realpath -- "$0")")
source "$scriptDir/output.sh"

if [[ ${1:-} == --help || ${1:-} == help ]]; then
  usage
  exit 0
fi

[[ $EUID -eq 0 ]] || fail 'Run as root'
[[ $# -ge 1 ]] || { usage; exit 1; }

cmd=$1
source "$scriptDir/snapshots.sh"
source "$scriptDir/validation.sh"
source "$scriptDir/session.sh"
source "$scriptDir/store.sh"
source "$scriptDir/devices.sh"
source "$scriptDir/journal.sh"
source "$scriptDir/reconcile.sh"
source "$scriptDir/raspberry-pi.sh"
source "$scriptDir/bootloader.sh"
source "$scriptDir/archive.sh"
source "$scriptDir/undo.sh"
source "$scriptDir/transaction.sh"

case $cmd in
  verify-boot) verify_boot;;

  check)
    [[ $# == 0 ]] || fail 'Usage: check [--online | TOP] [--verify-store]'
    check_target;;

  restore)
    [[ $# == 3 || $# == 4 ]] || { usage; exit 1; }

    id=$1
    phase=$2
    mode=$3
    efi=${4:-}

    valid_id "$id" || fail 'Invalid transaction ID'

    case $phase in
      pre) side=before;;
      post) side=after;;
      *) fail 'Invalid phase';;
    esac

    case $mode in
      root|home|both|system|combined) ;;
      *) fail 'Invalid mode';;
    esac

    if [[ $mode == system || $mode == combined ]]; then
      efi=$(resolve_efi "$efi")
    else
      [[ -z $efi ]] || fail 'Unexpected boot partition argument'
    fi

    record=$state/$id/transaction.json

    [[ -f $record && $(realpath -e -- "$record") == "$record" ]] || fail 'Missing or unsafe transaction record'
    jq -es --arg id "$id" '
      length == 1 and (.[0] | .transaction_id == $id and
        (.status as $s | ["complete","recovered","restored","failed","abandoned","awaiting-boot","activating","post"] | index($s) != null))
    ' "$record" >/dev/null || fail 'Source transaction not available'

    system=$(jq -er --arg side "$side" '.[$side].active_system' "$record")

    start_restore;;

  repair-boot)
    efi=
    if [[ $managed == false ]]; then
      [[ $# -ge 1 ]] || fail 'Expected boot partition by PARTUUID'
      efi=$1
      shift
    fi
    efi=$(resolve_efi "$efi")
    repair_generation "$@"
    mode=repair-boot
    phase=repair
    id=
    start_restore;;

  single)
    [[ $# == 2 && ( $1 == root || $1 == home ) ]] || fail 'Usage: single [TOP | --online] root|home NUMBER'
    phase=single
    mode=$1
    n=$2
    id=
    efi=
    system=
    start_restore;;

  undo)
    [[ $# == 1 ]] || fail 'Usage: undo [--online | TOP] RESTORE-ID'
    start_undo "$1";;

  resume)
    [[ $# == 0 ]] || fail 'Unexpected arguments'
    resume;;

  list|history|snapshots) show_listing;;

  purge)
    [[ ( $# == 2 && $2 == --yes && $dry_run == false ) || ( $# == 1 && $dry_run == true ) ]] ||
      fail 'Usage: purge [--online | TOP] RESTORE-ID --yes | --dry-run'
    purge_archive "$1";;

  *)
    usage
    fail 'Unknown action';;
esac
