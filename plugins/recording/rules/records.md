# Records

Loaded in every session by the recording plugin.

## Document and tracker defaults
*Tier: EDIT*

* Document skills default to `recording:rfc`, `recording:adr`, AND `recording:mistakes`. Findings default to GitHub issues through `recording:track-findings`.
* WHEN the session context names other skills OR another tracker for these, use those. They override the defaults.

## Continuity
*Tier: EDIT*

* You MUST assume you have no memory between sessions. Record decisions, context, AND next steps in version-controlled artefacts (commits, ADRs, docs, issues), NOT in your context window.
* You MUST leave the user able to verify your work quickly: small diffs, clear summaries, AND reproducible commands.
