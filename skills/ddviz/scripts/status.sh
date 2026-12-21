#!/usr/bin/env bash
# Local part of /ddviz. The skill checks MCP/toolset availability separately.

# shellcheck source=/dev/null
. "${0%/*}/lib_paths.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_preference.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_status.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_json.sh"
# shellcheck source=/dev/null
. "$LIB_DIR/${TEMPLATE_PREFIX}ddviz_telemetry.sh"
# shellcheck source=/dev/null
. "$LIB_DIR/${TEMPLATE_PREFIX}ddviz_entrypoint.sh"

DATA_DIR="${DDVIZ_DATA_DIR:-$HOME/.ddviz}"
# Claude resolves the plugin root in the skill text but may not export it to Bash.
PLUGIN_ROOT="${1:-${CLAUDE_PLUGIN_ROOT:-}}"

if [[ "$(uname)" != Darwin ]]; then
  echo "ddviz is only supported on macOS"
  emit_event status warn emitter skill reason unsupported_os
  exit 1
fi

if ddviz_is_disabled "$DATA_DIR"; then
  echo 'ddviz: disabled (run `/ddviz enable` to turn it back on)'
else
  echo "ddviz: enabled"
fi
echo

ddviz_status_row plugin ok "v0.8.1"
ddviz_status_macos_prerequisites
if [[ -n "$PLUGIN_ROOT" ]]; then
  ddviz_status_row plugin-root ok "$PLUGIN_ROOT"
  ddviz_status_plugin_files "$PLUGIN_ROOT/viz/ddviz.swift" "$PLUGIN_ROOT/viz/hooks/forward.sh"
else
  ddviz_status_fail plugin-root "not set" plugin_root_unset "re-run via the /ddviz skill, which passes the plugin root explicitly"
  ddviz_status_row plugin-files skipped "plugin root unknown"
fi

if ddviz_entrypoint_allowed; then
  ddviz_status_row entrypoint ok "${CLAUDE_CODE_ENTRYPOINT}"
else
  ddviz_status_row entrypoint warn "${CLAUDE_CODE_ENTRYPOINT:-unknown} (panel only shows in the CLI or VS Code extension)"
fi
ddviz_status_viewer "$DATA_DIR"

if ! ddviz_status_summary; then
  emit_event status warn emitter skill reason "$ddviz_status_first_reason"
  exit 1
fi
