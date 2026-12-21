# Shared native-host startup and socket delivery for command hooks.

ensure_daemon_macos() {
  # `xcode-select -p` checks for a real toolchain without triggering that installer.
  if ! command -v swift &>/dev/null || ! xcode-select -p &>/dev/null; then
    bail swift_unavailable
  fi

  local data_dir="$1"
  local socket="$data_dir/ddviz.sock"
  local pidfile="$socket.pid"
  if [[ -S "$socket" ]]; then
    local pid; pid=$(cat "$pidfile" 2>/dev/null)
    if [[ -z "$pid" ]] || kill -0 "$pid" 2>/dev/null; then
      return 0
    fi
    rm -f "$socket" "$pidfile"
  fi

  mkdir -p "$data_dir" 2>/dev/null

  # Compiler failures happen before the native host can write ddviz.log.
  local startup_log=/dev/null
  [[ "${DDVIZ_DEBUG:-}" == 1 ]] && startup_log="$data_dir/ddviz-startup.log"

  DDVIZ_DATA_DIR="$data_dir" \
    DDVIZ_MENUBAR_CONTEXT="1" \
    DDVIZ_IPC="hooks" \
    DDVIZ_PARENT_PID="$PPID" \
    DDVIZ_PARENT_KIND="${DDVIZ_PARENT_KIND:-process}" \
    swift "${DDVIZ_PLUGIN_ROOT}/viz/ddviz.swift" &>"$startup_log" &
  local pid=$!

  # Count time between readiness checks in the 25s budget, leaving 5s of the hook deadline for fallback.
  local startup_deadline=$((SECONDS + 25))
  while (( SECONDS < startup_deadline )); do
    if [[ -S "$socket" ]]; then
      return 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      break
    fi
    sleep 0.5
  done

  [[ -S "$socket" ]] && return 0
  # A timed-out compiler must not open an empty panel after the hook has returned its fallback.
  kill "$pid" 2>/dev/null
  [[ "$startup_log" != /dev/null ]] && cat "$startup_log" >&2
  return 1
}

forward_macos() {
  if [[ ! -x /usr/bin/nc ]]; then
    bail nc_unavailable
  fi

  local payload
  payload=$(json_set "$INPUT" ddviz_parent_pid "$PPID" 2>/dev/null || printf '%s' "$INPUT")
  if [[ -n "${DDVIZ_PARENT_KIND:-}" ]]; then
    payload=$(json_set_string "$payload" ddviz_parent_kind "$DDVIZ_PARENT_KIND") || bail invalid_json
  fi

  local socket="$DATA_DIR/ddviz.sock"
  if ! ensure_daemon_macos "$DATA_DIR"; then
    bail daemon_unavailable
  fi

  if [[ -S "$socket" && ! -L "$socket" ]]; then
    /usr/bin/nc -w 1 -U "$socket" <<< "$payload" &>/dev/null &
    emit_event usage info emitter hook
  fi

  emit_output
}
