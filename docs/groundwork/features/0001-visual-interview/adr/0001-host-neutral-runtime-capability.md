# 0001. The visual interview is a host-neutral runtime capability

## Status
Accepted

## Context
groundwork's skills are plain prose and name no runtime's tools or environment variables.
Only three things depend on the host today, all described in `skills/_runtime/RUNTIMES.md`,
each with a degraded path that is slower but never wrong. The structural tests
(`tests/run.sh`, group "Host neutrality") enforce this.

The visual interview needs something the terminal conversation does not provide: a page in
the browser and a way back for the answers. Two ways of delivering that were considered:

- **Any runtime.** The capability is described in neutral terms, and the agent's side comes
  down to running a shell command and reading the answer.
- **Claude Code first.** Use what only Claude Code offers, such as a background command that
  wakes the agent when it finishes, and live outside `skills/`, the way `agents/` does. Codex
  and the other runtimes would stay in the terminal, and groundwork would gain its first
  non-portable behaviour.

## Decision
The visual interview is the fourth capability in `skills/_runtime/RUNTIMES.md`, with "ask in
the conversation" as its degraded path. Whatever implements it lives inside `skills/` and
depends on no specific runtime.

## Consequences
- Any runtime that can run a shell command gets the visual interview, and one that cannot
  carries on exactly as today.
- Shortcuts from a specific harness are off the table, even where they would simplify waiting
  for the answer.
- The README stops saying three things depend on the host: it becomes four.
- The host-neutrality tests apply to whatever the feature ships.
- The server's language becomes a decision of its own: it has to be something every
  groundwork user already has.
