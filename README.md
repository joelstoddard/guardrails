# guardrails

Claude Code plugins that keep an agent honest while it builds, record what it decides
and finds, and let it delegate to specialists.

| Plugin | What it does |
|---|---|
| `building` | Blocks publishing as the user and commits on the default branch, gates tests on push, warns on lint, suppressions and long comments, and drives commit, rebase, stacked diffs, draft PRs, CI watching and pre-PR checks. Starts a ticket in its own worktree. Sets a per-session learning style (reading, seeing, doing, listening) on request. Turns on the `clear` output style: short, plain replies with the next action and any decision last |
| `recording` | Keeps findings tracked and lists them once when a request is done, switches them off for ticket work, nudges pending lessons, and drives ADRs, RFCs, mistake write-ups, project memory and self-improvement |
| `personas` | Seven specialist subagents (architect, data-engineer, qa-engineer, release-engineer, sre, security-engineer, technical-writer) and their delegation rules. Installs `building` and `recording` too |

Each plugin injects its standing rules at session and subagent start.

## Install

```bash
claude plugin marketplace add joelstoddard/guardrails
claude plugin install building@guardrails
claude plugin install recording@guardrails
claude plugin install personas@guardrails
```

Or declare it in `~/.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "guardrails": { "source": { "source": "github", "repo": "joelstoddard/guardrails" }, "autoUpdate": true }
  },
  "enabledPlugins": {
    "building@guardrails": true,
    "recording@guardrails": true,
    "personas@guardrails": true
  }
}
```

The plugins carry no `version`, so with `autoUpdate` every push to `main` arrives at the
next session.

Prerequisites: `jq`, and the `superpowers` plugin from `claude-plugins-official`
(`recording:rfc` and `recording:self-improvement` use its brainstorming and worktree skills).

## Research mode

`recording` has two modes. In research mode, the default, Claude lists what it notices outside
the task, and you decide what to file. With research mode off, Claude stays on the task and
ignores the rest.

- **For one session:** `/recording:research-mode off`, or `on`.
- **Your default:** set `research_mode` in the `recording` plugin's options.
- **For a ticket:** `/building:start-ticket <issue>` turns it off for you.

A leaked secret, a suspected vulnerability or a blocker is reported in both modes.

## Develop

```bash
claude --plugin-dir ./plugins   # loads all three from this checkout, replacing installed copies
bash tests/run.sh               # needs bash 4.1+, jq, the claude CLI, and Python 3 with PyYAML (or uv)
bash tests/lint.sh              # needs shellcheck and actionlint
bash tests/evals.sh building --runs 1   # behaviour evals (also recording, personas): real model usage, run locally by hand
```
