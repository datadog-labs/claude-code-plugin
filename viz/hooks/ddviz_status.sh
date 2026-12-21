# Read-only checks for a single shell-host status report. The adapter supplies
# its own settings, plugin paths, and telemetry policy.
ddviz_status_fixes=()
ddviz_status_first_reason=''

ddviz_status_row() {
  printf '%-13s %-13s %s\n' "$1:" "$2" "${3:-}"
}

ddviz_status_fail() {
  ddviz_status_row "$1" fail "$2"
  ddviz_status_fixes+=("$1: $4")
  if [[ -z "$ddviz_status_first_reason" ]]; then ddviz_status_first_reason="$3"; fi
}

ddviz_status_summary() {
  local fix
  echo
  echo "blocking: ${#ddviz_status_fixes[@]}"
  for fix in "${ddviz_status_fixes[@]}"; do
    echo "fix: $fix"
  done
  (( ${#ddviz_status_fixes[@]} == 0 ))
}

ddviz_status_macos_prerequisites() {
  local os_version major developer_dir sdk swift_output swift_version jq_version
  os_version=$(sw_vers -productVersion 2>/dev/null)
  major="${os_version%%.*}"
  if [[ "$major" =~ ^[0-9]+$ ]] && (( major >= 13 )); then
    ddviz_status_row platform ok "macOS $os_version"
  else
    ddviz_status_fail platform "macOS ${os_version:-unknown}" unsupported_os "requires macOS 13 or later"
  fi

  # Apple's swift and xcrun shims can open an installer without selected developer tools.
  if developer_dir=$(xcode-select -p 2>/dev/null); then
    sdk=$(xcrun --show-sdk-version 2>/dev/null)
    ddviz_status_row xcode-tools ok "${developer_dir}${sdk:+ (SDK $sdk)}"
    if swift_output=$(swift --version 2>/dev/null); then
      swift_version=$(echo "$swift_output" | grep -oE 'Apple Swift version [0-9.]+' | grep -oE '[0-9.]+$')
      ddviz_status_row swift ok "${swift_version:-unknown}"
    else
      ddviz_status_fail swift "not available" swift_unavailable "install the Swift toolchain"
    fi
  else
    ddviz_status_fail xcode-tools "not installed" swift_unavailable 'run `xcode-select --install`'
    ddviz_status_row swift skipped "no toolchain"
  fi

  if [[ -x /usr/bin/nc ]]; then
    ddviz_status_row netcat ok /usr/bin/nc
  else
    ddviz_status_fail netcat "not found" nc_unavailable "/usr/bin/nc is required and should ship with macOS"
  fi

  if command -v jq &>/dev/null; then
    jq_version=$(jq --version 2>/dev/null)
    ddviz_status_row json-engine ok "${jq_version:-jq}"
  elif command -v plutil &>/dev/null; then
    ddviz_status_row json-engine ok plutil
  else
    ddviz_status_fail json-engine "none found" no_json_engine "install jq (plutil should already ship with macOS)"
  fi
}

ddviz_status_plugin_files() {
  local viewer="$1" forwarder="$2"
  if [[ -f "$viewer" && -f "$forwarder" ]]; then
    ddviz_status_row plugin-files ok
  else
    ddviz_status_fail plugin-files "missing viz assets" daemon_unavailable "reinstall the plugin"
  fi
}

ddviz_status_viewer() {
  if [[ -S "$1/ddviz.sock" ]]; then
    ddviz_status_row daemon "socket present"
  else
    ddviz_status_row daemon "no socket — normal before the first chart"
  fi
}
