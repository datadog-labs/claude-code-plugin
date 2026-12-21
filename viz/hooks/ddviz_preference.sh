# The opt-out is shared by hook clients using the same DDViz data directory.
ddviz_is_disabled() {
  [[ -e "$1/DDVIZ_DISABLED" ]]
}

ddviz_enable() {
  local marker="$1/DDVIZ_DISABLED"
  if ! rm -f "$marker" 2>/dev/null; then
    echo "failed to enable: cannot remove $marker" >&2
    return 1
  fi
}

ddviz_disable() {
  local marker="$1/DDVIZ_DISABLED"
  mkdir -p "$1" 2>/dev/null
  if ! : > "$marker"; then
    echo "failed to disable: cannot write $marker" >&2
    return 1
  fi
}
