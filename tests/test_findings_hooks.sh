#!/usr/bin/env bash
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$DIR/helper.sh"
GATE="$DIR/../plugins/recording/hooks/scripts/findings-gate.sh"
CAPTURE="$DIR/../plugins/recording/hooks/scripts/findings-capture.sh"
REMIND="$DIR/../plugins/recording/hooks/scripts/findings-reminder.sh"
XDG_STATE_HOME="$(scratch_dir)" || exit 1
export XDG_STATE_HOME
PENDING="$XDG_STATE_HOME/claude-guardrails/pending/s1"

stop() { jq -n --arg m "$1" --argjson a "${2:-false}" '{session_id:"s1", last_assistant_message:$m, stop_hook_active:$a}'; }
# sub <message> [session] [agent_id] — a subagent's SubagentStop input
sub() { jq -n --arg m "$1" --arg s "${2:-s1}" --arg i "${3:-a1}" '{session_id:$s, agent_id:$i, agent_type:"sre", last_assistant_message:$m}'; }
report() { printf '## Result: DONE\n### Findings outside scope\n'; printf -- '- %s\n' "$@"; }

untracked='Done.
### Findings outside scope
- The cache never expires'
run_hook "$GATE" "$(stop "$untracked")"
assert_rc 0 "gate exits 0"
assert_out '"decision": "block"' "untracked finding blocks"
assert_out "The cache never expires" "reason names the finding"

run_hook "$GATE" "$(stop "$untracked" true)"
assert_eq "" "$OUT" "stop_hook_active lets the final message's own findings through"

run_hook "$GATE" "$(stop '### Findings outside scope
- The cache never expires https://github.com/o/r/issues/3
- Shared repo lint gap (asked)')"
assert_eq "" "$OUT" "tracked and asked findings pass"

run_hook "$GATE" "$(stop '### Findings outside scope
| Finding | Issue |
|---|---|
| The cache never expires | |')"
assert_out "The cache never expires" "an untracked finding in a table blocks (#154)"
run_hook "$GATE" "$(stop '### Findings outside scope
Finding | Issue
--- | ---
The cache never expires |')"
assert_out "The cache never expires" "an untracked finding in a table without leading pipes blocks"
run_hook "$GATE" "$(stop '### Findings outside scope
- Tracked one #3

**Also:**
- Retries are unbounded')"
assert_out "Retries are unbounded" "an untracked finding after a bold sub-label blocks (#154)"

run_hook "$CAPTURE" "$(sub "$(report 'Retries are unbounded' 'TTL unset')")"
assert_rc 0 "capture never blocks"
assert_eq "" "$OUT" "capture is silent"
assert_eq "[sre] Retries are unbounded
[sre] TTL unset" "$(cat "$PENDING/a1")" "capture keeps the subagent's findings for the session"
assert_eq "$PENDING/a1" "$(find "$PENDING/a1" -perm 600)" "pending findings are readable only by the user"

run_hook "$CAPTURE" "$(sub "$(report 'Retries have no upper bound' 'TTL unset')")"
assert_eq "[sre] Retries have no upper bound
[sre] TTL unset" "$(cat "$PENDING/a1")" "a retry replaces the same subagent's earlier report"

run_hook "$CAPTURE" "$(sub "$(report 'Disk fills up' )" s1 a2)"
run_hook "$GATE" "$(stop 'Step 1 of 3 done.')"
assert_eq "" "$OUT" "pending findings are held while the message lists no findings"
[ -e "$PENDING/a1" ] || { echo "  FAIL [a held stop keeps the pending findings]"; FAILS=1; }

own='### Findings outside scope
- Own finding #4'
run_hook "$GATE" "$(stop "All done.
$own")"
assert_out '"decision": "block"' "a findings list that leaves out pending findings blocks"
assert_out "[sre] Retries have no upper bound" "reason lists the first subagent's findings"
assert_out "[sre] Disk fills up" "reason lists the second subagent's findings"
assert_eq "0" "$(printf '%s' "$OUT" | grep -c 'Retries are unbounded')" "the replaced report is gone"
[ -e "$PENDING/a1" ] || { echo "  FAIL [a block keeps the pending findings]"; FAILS=1; }

run_hook "$GATE" "$(stop "Still not tracked.
$own" true)"
assert_eq "" "$OUT" "a continuation with nothing new is let through, so the gate cannot loop"

run_hook "$CAPTURE" "$(sub "$(report 'Queue has no dead-letter' )" s1 a3)"
run_hook "$GATE" "$(stop "Still working.
$own" true)"
assert_out "[sre] Queue has no dead-letter" "a finding captured during a continuation blocks that continuation's stop"
assert_eq "0" "$(printf '%s' "$OUT" | grep -c 'Disk fills up')" "findings already shown this turn are not listed again"

run_hook "$GATE" "$(stop "Next turn.
$own")"
assert_out "[sre] Disk fills up" "findings left out block again at the next findings list"

run_hook "$GATE" "$(stop 'Filed them.
### Findings outside scope
- Retries have no upper bound https://github.com/o/r/issues/7
- TTL unset (asked)
- Disk fills up (declined)')"
assert_out "[sre] Queue has no dead-letter" "only the pending finding left untracked is listed"
assert_eq "0" "$(printf '%s' "$OUT" | grep -c 'Retries have no upper bound')" "a tracked one is not"

run_hook "$GATE" "$(stop '### Findings outside scope
- Queue has no dead-letter o/r#9')"
assert_eq "" "$OUT" "once every pending finding is tracked, the stop passes"
[ -e "$PENDING" ] && { echo "  FAIL [a clean stop removes the session's pending findings]"; FAILS=1; }

run_hook "$CAPTURE" "$(sub "$(report 'Flaky test')" s1 a4)"
run_hook "$CAPTURE" "$(sub '## Result: DONE
### Findings outside scope
None.' s1 a4)"
[ -e "$PENDING/a4" ] && { echo "  FAIL [a retry with no findings clears the subagent's earlier ones]"; FAILS=1; }

run_hook "$CAPTURE" "$(sub "$(report 'x')" '../escape')"
[ -e "$XDG_STATE_HOME/claude-guardrails/escape" ] && { echo "  FAIL [unsafe session id is ignored]"; FAILS=1; }
run_hook "$CAPTURE" "$(sub "$(report 'x')" s1 '../../escape')"
[ -e "$XDG_STATE_HOME/claude-guardrails/escape" ] && { echo "  FAIL [unsafe agent id is ignored]"; FAILS=1; }

run_hook "$CAPTURE" "$(sub "$(report 'Cert expires soon')" s2 b1)"
s2() { jq -n --arg m "$1" '{session_id:"s2", last_assistant_message:$m}'; }
run_hook "$GATE" "$(s2 '### Findings outside scope
None.')"
assert_out "[sre] Cert expires soon" "an empty findings list still blocks on pending findings"
run_hook "$GATE" "$(s2 '## Report: **Findings outside scope**
- Own finding left untracked')"
assert_out "Own finding left untracked" "a heading with emphasis inside is a findings list"

run_hook "$GATE" '{}'
assert_eq "" "$OUT" "no message, no opinion"

# A report handed back through the tool is in the transcript, not in last_assistant_message (#2).
t="$(scratch_file)"
jq -nc --arg m "$(report 'Handed-back finding')" \
  '{type:"assistant", message:{content:[{type:"tool_use", name:"SubagentHandback", input:{message:$m}}]}}' > "$t"
run_hook "$CAPTURE" "$(jq -n --arg t "$t" '{session_id:"s1", agent_id:"a9", agent_type:"sre", last_assistant_message:"", agent_transcript_path:$t}')"
assert_eq "[sre] Handed-back finding" "$(cat "$PENDING/a9" 2>/dev/null)" "a report handed back through the tool is captured"

# The gate holds pending findings until a findings list, so each prompt names how many wait (#141).
prompt() { jq -n --arg s "$1" '{session_id:$s, prompt:"next"}'; }
run_hook "$REMIND" "$(prompt s3)"
assert_rc 0 "the reminder exits 0 with nothing pending"
assert_eq "" "$OUT" "no pending findings, no reminder"
run_hook "$CAPTURE" "$(sub "$(report 'Port clash' 'Log noise')" s3 c1)"
run_hook "$CAPTURE" "$(sub "$(report 'Port clash')" s3 c2)"
run_hook "$REMIND" "$(prompt s3)"
assert_rc 0 "the reminder never blocks"
assert_out "2 subagent finding(s) are pending" "the reminder counts each pending finding once"
assert_out "Findings outside scope" "the reminder names the heading that shows them"
assert_eq "0" "$(printf '%s' "$OUT" | grep -c 'decision')" "the reminder is a note, not a decision"
run_hook "$REMIND" "$(prompt '../escape')"
assert_eq "" "$OUT" "an unsafe session id gets no reminder"

# Focused mode silences all three hooks, and keeps what is already pending for when research mode returns.
mode() { bash "$DIR/../plugins/recording/lib/set-research-mode.sh" s4 "$1" >/dev/null; }
s4() { jq -n --arg m "$1" '{session_id:"s4", last_assistant_message:$m}'; }
run_hook "$CAPTURE" "$(sub "$(report 'Seen before the ticket')" s4 d1)"
mode off
run_hook "$CAPTURE" "$(sub "$(report 'Seen during the ticket')" s4 d2)"
assert_rc 0 "focused mode lets a subagent stop"
[ -e "$XDG_STATE_HOME/claude-guardrails/pending/s4/d2" ] && { echo "  FAIL [focused mode captures nothing]"; FAILS=1; }
run_hook "$REMIND" "$(prompt s4)"
assert_rc 0 "focused mode lets a prompt through"
assert_eq "" "$OUT" "focused mode has no reminder"
run_hook "$GATE" "$(s4 "$untracked")"
assert_rc 0 "focused mode lets a stop through"
assert_eq "" "$OUT" "focused mode never blocks a stop"
mode on
run_hook "$REMIND" "$(prompt s4)"
assert_out "1 subagent finding(s) are pending" "findings pending before focused mode count again after it"
run_hook "$GATE" "$(s4 "$untracked")"
assert_out "Seen before the ticket" "the gate works again in research mode"

# Without jq the hooks cannot read their input, so they stay out of the way.
NOJQ="$(scratch_dir)"
for c in bash cat dirname awk; do ln -s "$(command -v "$c")" "$NOJQ/$c"; done
for h in "$GATE" "$CAPTURE" "$REMIND" "$DIR/../plugins/recording/hooks/scripts/findings-rules.sh"; do
  PATH="$NOJQ" "$NOJQ/bash" "$h" </dev/null >/dev/null 2>&1; RC=$?
  assert_rc 0 "without jq ${h##*/} exits 0"
done

finish "findings-hooks"
