# Waysigns - implementation plan

The work is split into milestones (M0-M7, see `docs/design.md` section 11) and each milestone
into small tasks. One agent run implements exactly one task and ends with a commit. The
protocol agents follow is in `AGENTS.md` section 1. Current progress: `STATE.md`.

## Milestones

| ID | Name | Plan file | Status |
|---|---|---|---|
| M0 | Setup and spikes | `M0.md` | in progress |
| M1 | Data core (Vocab, Codec, Store, tests) | `M1.md` (written in task M1-00) | not started |
| M2 | Composer and display | written in M2-00 | not started |
| M3 | Network (party/raid, guild and whisper) | written in M3-00 | not started |
| M4 | Moderation and options | written in M4-00 | not started |
| M5 | Polish | written in M5-00 | not started |
| M6 | Closed alpha and public-channel review | written in M6-00 | not started |
| M7 | Public beta (user tags and pushes) | written in M7-00 | not started |

Plans for M1+ are written only when the previous milestone is done, because spike results
(M0) and earlier work change the details. Task `Mx-00` of each milestone is "write the
detailed plan for Mx" and is reviewed by the user before implementation starts.

## Conventions for plan files

- Task ID: `M<milestone>-<two digits>`, e.g. `M0-04`. Tasks added later get a letter
  suffix (`M0-07a`) so existing IDs never change.
- Task types:
  - `AGENT` - the agent works alone.
  - `AGENT+USER` - needs the user in the game (or a decision from the user).
- Each task spec has these fields:
  - **Type**, **Repo(s)**, **Depends on**
  - **Goal** - one or two sentences.
  - **Read first** - files or design sections to read.
  - **Steps** - numbered, concrete.
  - **Files** - what the task may create or change.
  - **Acceptance criteria** - checkboxes the agent verifies before committing.
  - **In-game check** - steps for the user (if any).
  - **Commit** - the commit message first line (per repo).
  - **Notes** - pitfalls, open questions.
- Size: a task should fit in one focused agent session (roughly 30-120 minutes of work). If
  a task grows beyond that, split it and record the split in `STATE.md`.

## Status markers (`STATE.md`)

| Marker | Meaning |
|---|---|
| `[ ]` | to do |
| `[~]` | started / waiting (for the user, an in-game test or a decision) |
| `[x]` | done (date + one-line result) |
| `[-]` | dropped (with the reason) |
