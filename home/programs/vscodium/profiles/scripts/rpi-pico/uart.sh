port=${PICO_UART_PORT:-}
baud=${PICO_UART_BAUD:-115200}

if [[ -z $port ]]; then
  shopt -s nullglob
  ports=(/dev/serial/by-id/usb-Raspberry_Pi_Debug_Probe*-if01)

  if (( ${#ports[@]} != 1 )); then
    echo "Expected one Debug Probe. Found ${#ports[@]}. Set PICO_UART_PORT." >&2
    exit 1
  fi

  port=${ports[0]}
fi

exec picocom --baud "$baud" "$port"