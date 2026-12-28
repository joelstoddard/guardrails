#!/usr/bin/env bash
# Research mode: an option holds the default, and a state file per session overrides it.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/helper.sh"
PLUGIN="$DIR/../plugins/recording"
SET="$PLUGIN/lib/set-research-mode.sh"
RULES="$PLUGIN/hooks/scripts/findings-rules.sh"
XDG_STATE_HOME="$(scratch_dir)" || exit 1
export XDG_STATE_HOME
unset CLAUDE_PLUGIN_OPTION_RESEARCH_MODE
MODES="$XDG_STATE_HOME/claude-guardrails/mode"
. "$PLUGIN/lib/mode.sh"

# option <value> <session> → the mode with the plugin option set to <value>
option() { CLAUDE_PLUGIN_OPTION_RESEARCH_MODE="$1" _guardrails_mode "$2"; }

assert_eq research "$(_guardrails_mode s1 2>&1)" "nothing set means research: Claude Code does not export an option's default"
assert_eq focused "$(option false s1)" "the option set to false means focused"
assert_eq research "$(option true s1)" "the option set to true means research"
assert_eq research "$(option nonsense s1)" "an option value it does not know never hides findings"

run_set() { OUT="$(bash "$SET" "$@" 2>&1)"; RC=$?; }
run_set s1 off
assert_rc 0 "off is accepted"
assert_out "Research mode is off for this session. These rules replace the earlier findings rules" "off names the new mode"
assert_out "$(cat "$PLUGIN/rules/findings-focused.md")" "off prints the focused rules"
assert_eq focused "$(_guardrails_mode s1)" "off makes this session focused"
assert_eq research "$(_guardrails_mode s2)" "another session keeps its own mode"
assert_eq "$MODES/s1" "$(find "$MODES/s1" -perm 600)" "the state file is readable only by the user"

run_set s1 on
assert_out "Research mode is on" "on names the new mode"
assert_out "$(cat "$PLUGIN/rules/findings-research.md")" "on prints the research rules"
assert_eq research "$(option false s1)" "the session's mode beats the option"

run_set s1 off
for bad in "" OFF maybe "on off" '../x'; do
  run_set s1 "$bad"
  assert_rc 0 "a bad argument still exits 0, so its message reaches the user [$bad]"
  assert_out "/recording:research-mode on|off" "a bad argument prints the usage [$bad]"
  assert_out "The mode did not change" "a bad argument says nothing changed [$bad]"
  assert_eq focused "$(_guardrails_mode s1)" "a bad argument changes nothing [$bad]"
done

: > "$MODES/s1"
assert_eq research "$(_guardrails_mode s1)" "an empty state file never hides findings"
assert_eq focused "$(option false s1)" "an empty state file falls back to the option"

_guardrails_mode_file ../escape; RC=$?
assert_rc 1 "an unsafe session id has no state file"
run_set ../escape off
assert_out "could not" "an unsafe session id is refused aloud"
[ -e "$XDG_STATE_HOME/claude-guardrails/escape" ] && { echo "  FAIL [an unsafe session id writes nothing]"; FAILS=1; }
printf 'off\n' > "$XDG_STATE_HOME/claude-guardrails/escape"
assert_eq research "$(_guardrails_mode ../escape)" "an unsafe session id reads nothing"

blocked="$(scratch_file)"
OUT="$(XDG_STATE_HOME="$blocked" bash "$SET" s1 off 2>&1)"; RC=$?
assert_rc 0 "a state file it cannot write still reports"
assert_out "could not" "a mode it could not save is not reported as set"
assert_eq 0 "$(printf '%s' "$OUT" | grep -c 'Research mode is off')" "a failed save does not claim the new mode"

# rules <event> <session> → the rules hook's output for that event
rules() { run_hook "$RULES" "$(jq -n --arg e "$1" --arg s "$2" '{hook_event_name:$e, session_id:$s}')"; }
bash "$SET" focused1 off >/dev/null
for e in SessionStart SubagentStart; do
  for pair in s9:findings-research.md focused1:findings-focused.md; do
    rules "$e" "${pair%%:*}"
    printf '%s' "$OUT" | jq -e --arg e "$e" --rawfile f "$PLUGIN/rules/${pair#*:}" \
      '.hookSpecificOutput == {hookEventName:$e, additionalContext:$f}' >/dev/null ||
      { echo "  FAIL [$e loads ${pair#*:}]: got $OUT"; FAILS=1; }
  done
done
run_hook "$RULES" '{}'
assert_rc 0 "no event, no error"
assert_eq "" "$OUT" "no event, no output"

grep -q 'recording:research-mode.*`off`' "$DIR/../plugins/building/skills/start-ticket/SKILL.md" ||
  { echo "  FAIL [start-ticket sets focused mode]"; FAILS=1; }

grep -q -- '--comments' "$DIR/../plugins/building/skills/start-ticket/SKILL.md" &&
  { echo "  FAIL [start-ticket reads the ticket's body: gh issue view --comments leaves it out when piped]"; FAILS=1; }

finish "research-mode"
