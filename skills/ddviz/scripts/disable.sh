#!/usr/bin/env bash
# Creates the opt-out marker. A running DDViz viewer exits when it sees the marker.

# shellcheck source=/dev/null
. "${0%/*}/lib_paths.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_preference.sh" || exit 1
# shellcheck source=/dev/null
. "$LIB_DIR/ddviz_json.sh"
# shellcheck source=/dev/null
. "$LIB_DIR/${TEMPLATE_PREFIX}ddviz_telemetry.sh"

DATA_DIR="${DDVIZ_DATA_DIR:-$HOME/.ddviz}"
if ! ddviz_is_disabled "$DATA_DIR"; then
  ddviz_disable "$DATA_DIR" || exit 1
  emit_event disable info emitter skill
fi
echo disabled
