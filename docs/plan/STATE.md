# Plan state

Agents: read this first, do the **Next task**, then update this file (see `AGENTS.md`
section 1). Markers: `[ ]` to do, `[~]` started/waiting, `[x]` done, `[-]` dropped.

## Current

- **Milestone:** M0 - Setup and spikes (`docs/plan/M0.md`)
- **Next task:** M0-03 - Dev install: `scripts/deploy-wow.ps1` (copy-based)

## M0 tasks

| Status | Task | Type | Result / notes |
|---|---|---|---|
| `[x]` | M0-01 Create the repo and agent instructions | AGENT | 2026-12-01: repo created (GitHub + local), AGENTS.md, design spec, M0 plan. |
| `[x]` | M0-02 Lint tooling: `scripts/lint.ps1` | AGENT | 2026-12-01: portable luacheck v1.2.0 added; Waysigns clean in PowerShell 5.1, cache reuse verified (workspace commit `1e67283`). |
| `[ ]` | M0-03 Dev install: `scripts/deploy-wow.ps1` | AGENT | |
| `[ ]` | M0-04 Declare and fetch the MVP libraries | AGENT | |
| `[ ]` | M0-05 Command router and dev probe | AGENT | |
| `[ ]` | M0-06 Map and minimap pin spike | AGENT | |
| `[ ]` | M0-07 Settings panel and Addon Compartment spike | AGENT | |
| `[ ]` | M0-08 Hidden channel spike | AGENT | |
| `[ ]` | M0-09 Lockdown watcher and throughput spike | AGENT | |
| `[ ]` | M0-10 In-game session 1 (solo) and results | AGENT+USER | |
| `[ ]` | M0-11 Network test kit | AGENT | |
| `[ ]` | M0-12 In-game session 2 (with a friend) and results | AGENT+USER | |
| `[ ]` | M0-13 Spike decisions and design update | AGENT+USER | |
| `[ ]` | M0-14 Remove spike code and close M0 | AGENT | |

## Blockers / notes

- GitHub `Goorka-Addons/Waysigns` has only the initial scaffold commit. Everything after it
  is local until the user explicitly asks to push.
- Drive D: is exFAT: junctions fail, so `link-wow.ps1` is not usable here; M0-03 adds
  `deploy-wow.ps1`.
- Lint is available via `..\scripts\lint.ps1 -Name Waysigns`; the pinned Windows executable
  is cached under workspace `.cache/tools/` (not tracked). No Lua installation is required.
- The two-player network test (M0-12) needs the user's friend (full account, same faction).
