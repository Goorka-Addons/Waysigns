# Plan state

Agents: read this first, do the **Next task**, then update this file (see `AGENTS.md`
section 1). Markers: `[ ]` to do, `[~]` started/waiting, `[x]` done, `[-]` dropped.

## Current

- **Milestone:** M0 - Setup and spikes (`docs/plan/M0.md`)
- **Next task:** M0-06 - Map and minimap pin spike

## M0 tasks

| Status | Task | Type | Result / notes |
|---|---|---|---|
| `[x]` | M0-01 Create the repo and agent instructions | AGENT | 2026-12-01: repo created (GitHub + local), AGENTS.md, design spec, M0 plan. |
| `[x]` | M0-02 Lint tooling: `scripts/lint.ps1` | AGENT | 2026-12-01: portable luacheck v1.2.0 added; Waysigns clean in PowerShell 5.1, cache reuse verified (workspace commit `1e67283`). |
| `[x]` | M0-03 Dev install: `scripts/deploy-wow.ps1` | AGENT | 2026-12-01: marker-protected robocopy deploy added and tested in PowerShell 5.1; Waysigns deployed to Forever (workspace commit `7f3f729`). |
| `[x]` | M0-04 Declare and fetch the MVP libraries | AGENT | 2026-12-01: MVP libraries declared, fetched (Ace3 Release-r1403, HereBeDragons 2.18-release) and deployed; all load paths verified, lint clean. |
| `[x]` | M0-05 Command router and dev probe | AGENT | 2026-12-01: command router and nil-safe client probe added; capped history/error logging and read-only position shortcut verified with mocked APIs, lint clean, deployed. |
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

- M0-05 adds `/waysigns probe [label]` (last 20 snapshots in `global.dev.probes`) and
  `/waysigns probe pos` (no SavedVariables writes). Error history is capped at 50 strings
  of 512 bytes, labels at 128 bytes. Mocked behavioral checks passed using the lint tool's
  Lua 5.4 runtime; Lua 5.1 lint is clean. Actual client/API results remain pending M0-10.
  The updated TOC/XML chain contains 58 existing paths, including both new dev files.
- GitHub `Goorka-Addons/Waysigns` has only the initial scaffold commit. Everything after it
  is local until the user explicitly asks to push.
- Drive D: is exFAT: use `..\scripts\deploy-wow.ps1 -Name Waysigns` instead of junctions.
  Local Forever and Retail paths are configured in gitignored `workspace.local.json`.
- Deployment checks passed: excluded development files, repeat copy with zero files copied,
  marker retention, preservation of unmarked folders, and removal of marked copies. The
  Forever game copy matches the source, including the MVP libraries fetched in M0-04.
- MVP libraries use `tag: latest`; M0-04 fetched Ace3 `Release-r1403` and HereBeDragons
  `2.18-release`. All 56 paths in the TOC/XML load chain exist; all 59 deployed library
  and addon files match the source by SHA256. `Libs/` remains gitignored and untracked.
  In-game loading (S1) is still unverified and is scheduled for M0-10.
- Lint is available via `..\scripts\lint.ps1 -Name Waysigns`; the pinned Windows executable
  is cached under workspace `.cache/tools/` (not tracked). No Lua installation is required.
- The two-player network test (M0-12) needs the user's friend (full account, same faction).
