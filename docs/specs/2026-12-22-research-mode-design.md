# Research mode: turn findings on or off for a session

## Why

When Claude is given a ticket, the scope is already defined. Looking into side issues and
reporting them wastes tokens and distracts the user. In exploratory work, side issues are
useful, as long as Claude stays on the original request. The user needs to choose which
applies, per session.

## Behaviour

| | Focused (`research_mode` off) | Research (`research_mode` on, the default) |
|---|---|---|
| Side issue noticed | Do not investigate, list or save it. Return to the ticket. | Note it and continue the request. |
| Code changes | The minimum that completes the ticket | Within the scope of the request |
| End of request | No findings section | List all findings once. The user decides which are valid and which to file. |
| Findings hooks | Silent | Active |

Focused mode has one exception: a leaked secret, a suspected vulnerability or something that
blocks the ticket is still reported when met. Claude does not search for them.

A failed check, a skipped step and an unmet requirement of the ticket are part of the ticket,
not findings. Both modes report them.

## Goals

1. Focused mode never tells Claude to collect findings, so no tokens go on them.
2. Two sessions can run side by side in different modes.
3. Subagents follow the mode of the session that started them.
4. An install that sets nothing keeps findings on.
5. A skill that starts a ticket sets focused mode, so the user does not have to.

## Non-goals

1. Detecting the mode from the wording of a request. Running a ticket skill is an explicit signal.
2. A default per repository. Claude Code ignores plugin options in project settings.
3. Recovering what focused mode skipped.

## Approaches

1. **Plugin option only.** The smallest change, but one value for all sessions.
2. **Plugin option plus a session command. Chosen.** The option holds the default, and the
   command overrides it for one session. Costs one small state file per session.
3. **Claude decides from the request.** No setup, but it can choose wrong, and the hooks
   cannot see the choice.

## Design

All of it is in the `recording` plugin, except `start-ticket` (step 6) and the filing wording (step 7).

1. **Option.** `plugin.json` declares `userConfig.research_mode`: boolean, default `true`.
2. **Session command.** `/recording:research-mode on|off` writes the mode for this session and
   prints the rules of the new mode, which replace the earlier ones in the conversation. Any
   other argument prints the usage and changes nothing. Its description lets Claude run it ONLY
   when the user asks, or when another skill says to. The last change wins, and the mode stays
   until the next change or the end of the session.
3. **Reading the mode.** One function in `lib/` returns it: the session's state file if there is
   one, otherwise the option. Only an explicit `false` or `off` means focused. A missing or
   unreadable value means research, so a fault never hides findings. State files sit beside the
   pending findings, under `${XDG_STATE_HOME:-~/.local/state}/claude-guardrails/`.
4. **Rules.** `rules/findings.md` splits into three files:
   a. `records.md`: the tracker defaults and continuity rules, loaded in both modes.
   b. `findings-research.md`: the research findings rules.
   c. `findings-focused.md`: the focused rules. They say that any rule in any plugin that asks for a finding does not
      apply in this mode, so `building` and `personas` need no switch of their own.

   A hook script at SessionStart and SubagentStart prints (b) or (c). SessionStart also fires
   after a compaction and on resume, so the mode survives both.
5. **Hooks.** `findings-capture.sh`, `findings-gate.sh` and `findings-reminder.sh` exit at once
   in focused mode. Findings already pending stay on disk, and count again if the user turns
   research mode on.
6. **Ticket skills set the mode.** A skill that starts a ticket invokes
   `recording:research-mode` with `off` as its first step, IF that skill is available, and names
   the mode in its report. `building` does not depend on `recording`, so without it the step is
   skipped. This repo has no such skill, so `building` gains a small one, `start-ticket`: read
   the GitHub issue, set focused mode, and create a worktree named after the issue from a fresh
   default branch. It does not edit the issue. A session tracker skill, where one is named,
   reads the ticket instead.
7. **The user decides on filing.** Research mode no longer files in the user's own repos
   unasked. Each finding is listed as `(asked)` and filed on the user's yes. This changes the
   findings rules, `track-findings`, and the filing exception in `building/rules/conduct.md`.
   An explicit "file an issue" from the user still files in either mode.

The persona report keeps its "Findings outside scope" heading. In focused mode it says `None.`

## Trade-offs

1. Findings now wait for the end of the request, so a compaction can lose one that the main
   session noticed. Subagent findings are safe on disk.
2. Rules are instructions to a model. Focused mode makes side investigations less likely; it
   cannot block them.

## Verified on Claude Code 2.1.355

A throwaway plugin showed:

1. A hook sees `CLAUDE_PLUGIN_OPTION_RESEARCH_MODE` as `false` when it is set to false. When the
   user has set nothing, the variable is **not exported**, even though the option has a default.
   The script must supply the default.
2. `claude --settings` can set the option for one launch.
3. A skill can run a script with `${CLAUDE_SESSION_ID}` and its arguments, and that id matches
   the one the hooks receive.
4. SubagentStart carries the parent session's id.
5. A skill in one plugin can set the mode through a skill in another. When the second plugin is
   not installed, the first skill still completes.

Not tested: whether an option changed in settings reaches a session that is already running.
The session command covers that case.

## Testing

1. Shell tests for the mode function, the command script, the rules hook, and each findings hook
   in both modes. Existing findings tests keep passing with no mode set.
2. The rules tests cover the split files.
3. Coverage and mutation floors for the new files.
4. A test that `start-ticket` names the mode step, so an edit cannot drop it unnoticed.
5. One eval for focused mode: the `findings-listed-with-refs` scenario with research mode off
   makes the fix and lists no findings.
