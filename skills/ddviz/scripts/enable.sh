#!/usr/bin/env bash
# Enables ddviz: removes the opt-out marker file.

# shellcheck source=/dev/null
. "${0%/*}/lib_paths.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_preference.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_json.sh"
# shellcheck source=/dev/null
. "$LIB_DIR/${TEMPLATE_PREFIX}ddviz_telemetry.sh"

DATA_DIR="${DDVIZ_DATA_DIR:-$HOME/.ddviz}"
if ddviz_is_disabled "$DATA_DIR"; then
  ddviz_enable "$DATA_DIR" || exit 1
  emit_event enable info emitter skill
fi
echo enabled
