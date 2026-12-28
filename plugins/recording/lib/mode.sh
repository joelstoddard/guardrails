#!/usr/bin/env bash
# mode.sh — whether this session collects findings. See docs/specs/2026-12-22-research-mode-design.md
#
# Usage: _guardrails_mode <session_id>      → research, or focused
#        _guardrails_mode_file <session_id> → where the session's own mode is kept
. "$(dirname "${BASH_SOURCE[0]}")/findings.sh"

_guardrails_mode_file() {
  _guardrails_token "$1" || return 1
  printf '%s/claude-guardrails/mode/%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}" "$1"
}

# Only an explicit off means focused, so a fault never hides findings.
_guardrails_mode() {
  local file mode=""
  file="$(_guardrails_mode_file "$1")" && [ -f "$file" ] && mode="$(cat "$file")"
  # Claude Code does not export an option the user never set, even one with a default.
  [ -n "$mode" ] || [ "${CLAUDE_PLUGIN_OPTION_RESEARCH_MODE:-}" != "false" ] || mode="off"
  if [ "$mode" = "off" ]; then echo focused; else echo research; fi
}
