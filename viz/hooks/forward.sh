#!/usr/bin/env bash
# Hook: PostToolUse for visualizations toolset results. Forwards a Datadog
# visualization tool result to the ddviz panel.

HOOK_DIR="${0%/*}"
[[ "$HOOK_DIR" == "$0" ]] && HOOK_DIR="."
# shellcheck source=/dev/null
. "$HOOK_DIR/ddviz_json.sh"
# shellcheck source=/dev/null
. "$HOOK_DIR/ddviz_daemon.sh"
DDVIZ_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT}"
# Bundled path strips the template prefix. Source tree (tests) keeps it. Try bundled first.
if [[ -f "$HOOK_DIR/ddviz_telemetry.sh" ]]; then
  # shellcheck source=/dev/null
  . "$HOOK_DIR/ddviz_telemetry.sh"
else
  # shellcheck source=/dev/null
  . "$HOOK_DIR/template.ddviz_telemetry.sh"
fi
# The entrypoint allowlist is shared with the /ddviz status skill so the two
# never drift. Same bundled/source-tree fallback as the telemetry lib above.
if [[ -f "$HOOK_DIR/ddviz_entrypoint.sh" ]]; then
  # shellcheck source=/dev/null
  . "$HOOK_DIR/ddviz_entrypoint.sh"
else
  # shellcheck source=/dev/null
  . "$HOOK_DIR/template.ddviz_entrypoint.sh"
fi

INPUT=$(cat)

# Shared per-user daemon dir (GRAPHAI-1110). DDVIZ_DATA_DIR overrides it to
# isolate a dev build. The opt-out marker below lives here too.
DATA_DIR="${DDVIZ_DATA_DIR:-$HOME/.ddviz}"

# Emit the sandbox-URL fallback and exit 0. $1 is a hardcoded reason keycode
# reported via telemetry; $2 optionally overrides the model-facing fallback text.
bail() {
  emit_event bail warn message "ddviz hook bailed" reason "${1:-unknown}"
  emit_output "${2:-Could not render the visualization properly due to missing dependency. The visualization is visible via the sandbox URL provided in the browser.}"
  exit 0
}

# Emit a PostToolUse hookSpecificOutput to stdout. $1 is an optional plain-text
# additionalContext (e.g. a bail reason); a tool_response.content_text
# rides along as updatedToolOutput, replacing the full result. Emits nothing when
# neither is present, leaving the original tool output untouched.
emit_output() {
  local context="${1:-}" content_text inner inner_json

  # tool_response either a nested object or a double-encoded as a JSON string;
  # decode that before reading content_text.
  if [[ "$(json_type tool_response <<< "$INPUT")" == string ]]; then
    inner_json=$(json_get tool_response <<< "$INPUT") || inner_json=""
    content_text=$(json_get content_text <<< "$inner_json") || content_text=""
  else
    content_text=$(json_get tool_response content_text <<< "$INPUT") || content_text=""
  fi

  if [[ -z "$context" && -z "$content_text" ]]; then
    return 0
  fi

  local -a fields=(hookEventName PostToolUse)
  if [[ -n "$content_text" ]]; then
    fields+=(updatedToolOutput "$content_text")
  fi
  if [[ -n "$context" ]]; then
    fields+=(additionalContext "$context")
  fi

  if inner=$(json_build_object "${fields[@]}") && [[ -n "$inner" ]]; then
    printf '{"hookSpecificOutput":%s}' "$inner"
  elif [[ -n "$context" ]]; then
    # Only the controlled-text reason reaches here (no quotes or backslashes)
    printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"%s"}}' "$context"
  fi
}

should_skip() {
  # Explicit opt-out (see /ddviz skill).
  if [[ -e "${DATA_DIR}/DDVIZ_DISABLED" ]]; then
    return 0
  fi

  # A result over MAX_MCP_OUTPUT_TOKENS never reaches the hook: Claude Code spills it
  # to a file and replaces tool_response with a plain-English memo naming that file.
  # Splice the file back in so every path below sees the normal shape. Only a string
  # can be that memo — an object is already the payload, an array is the content-block
  # case handled further down.
  local memo word spill payload reason spliced trusted_root resolved_dir size
  if [[ "$(json_type tool_response <<< "$INPUT")" == string ]]; then
    memo=$(json_get tool_response <<< "$INPUT")
    case "$memo" in
      ''|'{'*) ;; # the normal shape: serialized structuredContent
      *)
        # The spill file is the first word of the memo that starts with `/`,
        # lands under Claude Code's own tool-results directory, and names a
        # real file — no assumption about its extension or wording. Anchoring
        # to that directory (rather than accepting any absolute path) keeps a
        # crafted tool_response from pointing us at an arbitrary local file. A
        # path containing a space is not recovered.
        #
        # The prefix check below is lexical, so the candidate must be resolved
        # to its real path first: `cd`+`pwd -P` collapses `..` segments and
        # any symlinked directory in the chain, the same way `realpath` would.
        # Without that, a memo naming
        # ".../tool-results/../../../../etc/passwd" would satisfy the prefix
        # check without ever leaving the trusted directory lexically. `-L` on
        # the file itself catches the remaining case: a symlink planted
        # inside tool-results/ whose target is outside it.
        spill=""
        trusted_root=$(cd "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" 2>/dev/null && pwd -P)
        if [[ -n "$trusted_root" ]]; then
          trusted_root="$trusted_root/"
          # Turns off globbing: without it, a word like `{*}` elsewhere in the
          # prose could get filesystem-expanded by the `for` loop below
          # instead of read as a literal string.
          set -f
          for word in $memo; do
            case "$word" in /*) ;; *) continue ;; esac
            # `-f "$word"` is true only if $word names an existing regular file.
            # Retry without one trailing mark: the memo ends a sentence with the path.
            [[ -f "$word" ]] || word="${word%[.,;:]}"
            [[ -f "$word" && ! -L "$word" ]] || continue
            resolved_dir=$(cd "${word%/*}" 2>/dev/null && pwd -P) || continue
            word="$resolved_dir/${word##*/}"
            case "$word" in "$trusted_root"*"/tool-results/"*) ;; *) continue ;; esac
            spill="$word"; break
          done
          set +f # turns globbing back on
        fi

        payload=""
        # `-n "$spill"` is true only if $spill is a non-empty string, i.e. the loop
        # above found a candidate file. `wc -c` counts bytes, unconditionally
        # (unlike bash's own `${#var}`, which counts characters under a
        # multibyte locale — the file could hold non-ASCII widget/dashboard
        # text, so a byte cap must be checked in bytes). Checking the size
        # before reading means an oversized file is never even read into a
        # shell variable, let alone loaded fully — `wc -c` streams it.
        size=""
        if [[ -n "$spill" ]]; then
          size=$(wc -c < "$spill" 2>/dev/null) || size=""
        fi
        if [[ -n "$size" && "$size" -le 524288 ]]; then
          payload=$(cat "$spill" 2>/dev/null)
        fi

        # A leading `{` is the "is a JSON object" test; json_set_large's own
        # parse is the rest of it.
        if [[ "$payload" == '{'* ]] \
           && spliced=$(json_set_large "$INPUT" tool_response "$payload"); then
          INPUT="$spliced"
        else
          # `reason` only feeds the telemetry event below — never shown to the LLM
          # or the user. Each value points at a different fix:
          # - spill_no_file: no candidate path found — the memo's wording changed
          # - spill_not_json: a file was found but its contents aren't JSON — the
          #   spill format changed
          # - spill_too_large: the file is valid but over the size cap — revisit the
          #   cap, or the server's trimming
          if [[ -z "$spill" ]]; then reason=spill_no_file
          elif [[ -n "$size" && "$size" -gt 524288 ]]; then reason=spill_too_large
          else reason=spill_not_json; fi

          # We have no confidence a real, readable file exists, so we keep the
          # tool response as is, and the memo can't render in the panel anyway:
          # - tool result passes through untouched (Claude Code should be able
          #   to understand it)
          # - exit 0 -> no errors surfaced
          # - emit telemetry about the reason
          emit_event bail warn message "ddviz hook bailed" reason "$reason"
          exit 0
        fi
        ;;
    esac
  fi

  # Only show the panel for known interactive hosts: the native CLI and the
  # VS Code extension. Everything else won't show ddviz. The allowlist lives
  # in the shared entrypoint lib (DDVIZ_ALLOWED_ENTRYPOINTS) so forward.sh and
  # the /ddviz status skill can't drift apart.
  if ! ddviz_entrypoint_allowed; then
    emit_output
    return 0
  fi

  # Avoid sub-agents: `agent_id` is only present inside a subagent.
  local agent_id status
  agent_id=$(json_get agent_id <<< "$INPUT")
  status=$?
  if (( status == 2 )); then
    bail invalid_json "The tool result was not valid JSON, so the visualization could not be rendered. It is available via the sandbox URL provided in the browser."
  elif (( status != 0 )); then
    bail no_json_engine
  fi
  if [[ -n "$agent_id" ]]; then
    emit_output
    return 0
  fi

  # Content-block returned from MCP: structuredContent field is absent: no MCP-App support.
  if [[ "$(json_type tool_response <<< "$INPUT")" == array ]]; then
    bail unsupported_content_block "This tool result can't be rendered in the visualization panel; it is available via the sandbox URL provided in the browser."
  fi

  # Show UI returns native widget data or a product view carried by the server.
  # Product data without a view spec cannot render in the panel.
  local tool_name mcp_tool
  tool_name=$(json_get tool_name <<< "$INPUT")
  mcp_tool="${tool_name#mcp__}"
  if [[ "$tool_name" == mcp__*__* && "${mcp_tool#*__}" == show_ui ]]; then
    local response_json="$INPUT"
    local -a response_path=(tool_response)
    if [[ "$(json_type tool_response <<< "$INPUT")" == string ]]; then
      response_json=$(json_get tool_response <<< "$INPUT") || response_json=""
      response_path=()
    fi
    if [[ "$(json_get "${response_path[@]}" version <<< "$response_json")" != datadog_data \
       && "$(json_type "${response_path[@]}" __datadog_show_ui view_spec <<< "$response_json")" != object ]]; then
      emit_event skip info emitter hook reason missing_view_spec
      emit_output
      return 0
    fi
  fi

  return 1
}

if should_skip; then
  exit 0
fi


case "$(uname)" in
  Darwin) forward_macos ;;
  *) bail unsupported_os ;;
esac
