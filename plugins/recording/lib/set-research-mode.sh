#!/usr/bin/env bash
# Set research mode for one session, and print the rules that now apply.
# Usage: set-research-mode.sh <session_id> <on|off>. Run by the research-mode skill, so every
# outcome exits 0: a skill whose command fails never shows its message.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$ROOT/lib/mode.sh"
umask 077
case "$2" in
  on) rules=findings-research.md ;;
  off) rules=findings-focused.md ;;
  *) echo "Usage: /recording:research-mode on|off. The mode did not change."; exit 0 ;;
esac
if ! file="$(_guardrails_mode_file "$1")" || ! mkdir -p "${file%/*}" || ! printf '%s\n' "$2" > "$file"; then
  echo "Research mode could not be saved for this session, so the mode did not change."
  exit 0
fi
printf 'Research mode is %s for this session. These rules replace the earlier findings rules:\n\n' "$2"
cat "$ROOT/rules/$rules"
