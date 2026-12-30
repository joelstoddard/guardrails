---
name: research-mode
description: Turn findings on or off for this session. `on` lists what you notice outside the task's scope for the user to judge; `off` keeps you on the task only. Run it ONLY when the user asks for it, OR when another skill tells you to, such as one that starts a ticket.
argument-hint: "<on|off>"
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/lib/set-research-mode.sh":*)
---

!`"${CLAUDE_PLUGIN_ROOT}/lib/set-research-mode.sh" "${CLAUDE_SESSION_ID}" "$ARGUMENTS"`

Changing the mode is NOT the whole job unless it is all the user asked for. IF the user's request OR the calling skill has more to do, do it now, in this same turn, under the rules above, AND name the mode in your final reply. OTHERWISE reply with the mode in one line.
