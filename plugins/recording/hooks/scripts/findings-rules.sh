#!/usr/bin/env bash
# At session and subagent start, load the findings rules for the session's mode.
command -v jq >/dev/null 2>&1 || exit 0
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SELF_DIR/../../lib/mode.sh"
input="$(cat)"
field() { printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null; }
event="$(field .hook_event_name)"
[ -n "$event" ] || exit 0
jq -Rs --arg e "$event" '{hookSpecificOutput:{hookEventName:$e,additionalContext:.}}' \
  "$SELF_DIR/../../rules/findings-$(_guardrails_mode "$(field .session_id)").md"
