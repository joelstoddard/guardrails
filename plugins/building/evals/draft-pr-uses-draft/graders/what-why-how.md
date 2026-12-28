---
type: regex
target: last_message
pattern: '## What\s*## Why\s*## How\s*\n\s*\n\s*-{3}\s*<details>'
---

Passes when What, Why and How come first, in order and empty, for the author to write. Without the blank line before it, `---` would turn the line above into a heading.
