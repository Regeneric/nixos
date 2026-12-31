use() {
  local cmd=$1
  log_status "using $*"
  shift

  if [[ $cmd != flake || ${1:-} != /etc/nixos#* ]]; then
    "use_$cmd" "$@"
    return $?
  fi

  watch_dir /etc/nixos/home/programs/vscodium
  watch_dir /etc/nixos/development

  unset HKK_CODIUM_ROOT HKK_CODIUM_TRUST HKK_DEVSHELL HKK_DEVSHELL_ROOT

  if [[ $# == 2 && $2 == trusted ]]; then
    use_flake "$1" || return 1

    export HKK_CODIUM_ROOT="$PWD"
    export HKK_CODIUM_TRUST=1
  else
    use_flake "$@" || return 1
  fi

  export HKK_DEVSHELL="${1#*#}"
  export HKK_DEVSHELL_ROOT="$PWD"
}