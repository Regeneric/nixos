fail() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

usage='Usage: hkk-rescue status | generations | {install|update|reboot} [--dry-run]
       hkk-rescue cleanup [--generation NUMBER] [--dry-run]'
dry_run=false
requested=
action=${1:-}
parse_cleanup() {
  while (( $# )); do
    case $1 in
      --generation)
        [[ -z $requested && ${2:-} =~ ^[1-9][0-9]{0,8}$ ]] || fail "$usage"
        requested=$2
        shift 2 ;;
      --dry-run)
        [[ $dry_run == false ]] || fail "$usage"
        dry_run=true
        shift ;;
      *) fail "$usage" ;;
    esac
  done
}

case $action in
  -h|--help) printf '%s\n' "$usage"; exit 0 ;;
  status) [[ $# == 1 ]] || fail "$usage" ;;
  generations) [[ $# == 1 ]] || fail "$usage"; dry_run=true ;;
  cleanup) parse_cleanup "${@:2}" ;;
  install|update|reboot)
    if [[ $# == 2 && $2 == --dry-run ]]; then dry_run=true
    elif [[ $# != 1 ]]; then fail "$usage"
    fi ;;
  *) fail "$usage" ;;
esac

[[ $EUID == 0 ]] || fail 'Run as root'
if [[ ${HKK_RESCUE_PRIVATE:-} != 1 ]]; then
  exec unshare --mount --propagation private -- env HKK_RESCUE_PRIVATE=1 "$0" "$@"
fi
umask 077
export LC_ALL=C
exec 9>>/run/lock/hkk-rescue.lock
flock -n 9 || fail 'Another Rescue operation is running'

resolve_devices
if [[ $action == install || $action == update || $action == generations || $action == cleanup ]]; then
  [[ -n $target ]] || fail 'Rescue deployment is not configured for this host'
  prepare_rescue
  case $action in
    generations|cleanup) manage_generations "$requested" ;;
    *) deploy ;;
  esac
  exit 0
fi
inspect_loader
read_firmware
printf 'UEFI entry: Boot%s\nBootNext: %s\n' "$boot_id" "${boot_next:-unset}"
if [[ $action == reboot ]]; then reboot_rescue; fi
