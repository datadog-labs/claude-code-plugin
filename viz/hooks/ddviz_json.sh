# Build a JSON object from KEY VALUE pairs. jq/plutil encode safely.
#   0: ok           1: no JSON engine
json_build_object() {
  if command -v jq &>/dev/null; then
    # `--arg` per pair (not one `--args`) keeps a leading `-` in a value from
    # being mis-lexed as an option.
    local -a args=()
    while (( $# )); do args+=(--arg "$1" "$2"); shift 2; done
    jq -nc "${args[@]}" '$ARGS.named'
  elif command -v plutil &>/dev/null; then
    local doc='<plist version="1.0"><dict/></plist>'
    while (( $# )); do
      doc=$(printf '%s' "$doc" | plutil -insert "$1" -string "$2" -o - - 2>/dev/null) || return 1
      shift 2
    done
    printf '%s' "$doc" | plutil -convert json -o - - 2>/dev/null
  else
    return 1
  fi
}

# Set KEY to a raw JSON VALUE on a JSON object.
#   0: ok           1: no JSON engine           2: malformed JSON
json_set() {
  local object="$1" key="$2" value="$3"
  if command -v jq &>/dev/null; then
    jq -c --arg k "$key" --argjson v "$value" '.[$k] = $v' <<< "$object" 2>/dev/null || return 2
  elif command -v plutil &>/dev/null; then
    # -replace, not -insert: -insert fails outright when the key already exists.
    printf '%s' "$object" | plutil -replace "$key" -json "$value" -o - - 2>/dev/null || return 2
  else
    return 1
  fi
}

# Like json_set, but VALUE is plain text that must be JSON-encoded as a string.
json_set_string() {
  local encoded
  encoded=$(json_build_object value "$3") || return 1
  # Strip the single-field object wrapper, keeping the JSON-encoded string intact.
  encoded="${encoded#*:}"
  encoded="${encoded%\}}"
  json_set "$1" "$2" "$encoded"
}

# Like json_set, but VALUE may be large (a recovered spill file, up to
# forward.sh's size cap) rather than a small string. On jq, it's passed via a
# temp file with --slurpfile instead of --argjson, so it never has to fit
# inside this process's argv/ARG_MAX budget — unlike json_set's two other call
# sites (both small, fixed-shape values), this one carries arbitrary-sized
# recovered JSON. plutil has no file-based equivalent for -json, so that
# branch is unchanged and keeps the same argv-size exposure as before.
#   0: ok           1: no JSON engine           2: malformed JSON
json_set_large() {
  local object="$1" key="$2" value="$3"
  if command -v jq &>/dev/null; then
    local tmp status
    # mktemp, not a PID-based name: it creates the file atomically with a
    # random suffix and mode 0600, so another local account sharing $TMPDIR
    # can't guess the path to plant a symlink there or read the recovered
    # payload before it's removed below.
    tmp=$(mktemp "${TMPDIR:-/tmp}/ddviz-json_set_large.XXXXXX") || return 2
    printf '%s' "$value" > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 2; }
    jq -c --arg k "$key" --slurpfile v "$tmp" '.[$k] = $v[0]' <<< "$object" 2>/dev/null
    status=$?
    rm -f "$tmp"
    [[ $status -eq 0 ]] || return 2
  elif command -v plutil &>/dev/null; then
    printf '%s' "$object" | plutil -replace "$key" -json "$value" -o - - 2>/dev/null || return 2
  else
    return 1
  fi
}

# Read the JSON on stdin and print the scalar at a keypath (one component per
# argument). Prints nothing when the path is absent or not a scalar.
#   0: ok           1: no JSON engine           2: malformed JSON
json_get() {
  local json; json=$(cat)
  if command -v jq &>/dev/null; then
    # `?` treats a bad index as absent; a parse failure still trips `|| return 2`.
    jq -r 'getpath($ARGS.positional)? // empty' --args "$@" <<< "$json" 2>/dev/null || return 2
  elif command -v plutil &>/dev/null; then
    # `plutil -lint` misreads a JSON object as an OpenStep plist; convert to validate.
    plutil -convert json -o /dev/null - <<< "$json" &>/dev/null || return 2
    # Only print on success: a missing key must yield nothing. Some plutil
    # versions write the "no value at key path" error to stdout, so piping its
    # output straight through would leak that text as a bogus value.
    local IFS=. value
    if value=$(plutil -extract "$*" raw -o - - <<< "$json" 2>/dev/null); then
      printf '%s' "$value"
    fi
  else
    return 1
  fi
}

# Read the JSON on stdin and print the JSON type ("array"/"object"/"string"/…)
# at a keypath. Prints nothing when the path is absent.
#   0: ok           1: no JSON engine           2: malformed JSON
json_type() {
  local json; json=$(cat)
  if command -v jq &>/dev/null; then
    jq -r 'getpath($ARGS.positional)? | type' --args "$@" <<< "$json" 2>/dev/null || return 2
  elif command -v plutil &>/dev/null; then
    plutil -convert json -o /dev/null - <<< "$json" &>/dev/null || return 2
    local IFS=. out
    if out=$(plutil -extract "$*" json -o - - <<< "$json" 2>/dev/null); then
      case "$out" in
        \[*) printf array ;;
        \{*) printf object ;;
        *)   printf other ;;
      esac
    elif plutil -extract "$*" raw -o - - <<< "$json" &>/dev/null; then
      printf string
    fi
  else
    return 1
  fi
}
