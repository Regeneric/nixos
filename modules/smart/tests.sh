mode=$1
shift

case "$mode" in
  prompt)
    unit=$1
    test=$2
    confirmation=$3
    seconds=$4
    shift 4

    if [[ "$confirmation" == true ]]; then
      drives=$(printf '%s\n' "$@" | sed 's|.*/||' | paste -sd ',' -)

      if ! answer=$(timeout "${seconds}s" notify-send \
        --app-name=SMART \
        --icon=drive-harddisk \
        --expire-time="$((seconds * 1000))" \
        --action=yes=Yes --action=no=No \
        "Scheduled SMART self-test" \
        "Start the $test self-test?\nDrives: $drives"); then
        exit 0
      fi

      [[ "$answer" == yes ]] || exit 0
    fi

    if ! systemctl --system --no-ask-password start "$unit"; then
      notify-send --app-name=SMART "SMART self-test error" \
        "Could not start the self-test on all selected drives. Check the journal for $unit."
      exit 1
    fi
    ;;

  run)
    test=$1
    shift
    status=0

    for disk in "$@"; do
      probe_status=0
      info=$(smartctl -j -c -l selftest "$disk") || probe_status=$?

      # The lowest three bits indicate command, device or SMART command errors.
      if (( probe_status & 7 )); then
        printf 'Cannot read SMART self-test status: %s\n' "$disk" >&2
        status=1
        continue
      fi

      if ! jq -e '
        .nvme_self_test_log.current_self_test_operation.value == 0 or
        (.ata_smart_data.capabilities.self_tests_supported == true and
         (.ata_smart_data.self_test.status.value // 255) < 240)
      ' <<< "$info" >/dev/null; then
        printf 'Skipping %s (busy, unsupported or unknown self-test status)\n' "$disk"
        continue
      fi

      smartctl -t "$test" "$disk" || status=1
    done

    exit "$status"
    ;;

  *)
    printf 'Unknown SMART self-test mode: %s\n' "$mode" >&2
    exit 2
    ;;
esac
