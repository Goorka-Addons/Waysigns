# Plan state

Agents: read this first, do the **Next task**, then update this file (see `AGENTS.md`
section 1). Markers: `[ ]` to do, `[~]` started/waiting, `[x]` done, `[-]` dropped.

## Current

- **Milestone:** M1 - Data core (`docs/plan/M1.md`)
- **Next task:** M1-05 - Apply votes, visibility and author deletions

## M1 tasks

| Status | Task | Type | Result / notes |
|---|---|---|---|
| `[x]` | M1-00 Write and review the detailed M1 plan | AGENT+USER | 2026-12-03: user approved the plan and the proposed data and protocol rules. |
| `[x]` | M1-01 Initialize and migrate the versioned SavedVariables | AGENT | 2026-12-03: schema 1 defaults and migration verified with real AceDB. Newer saves are left unopened. Four Lua 5.1 tests and lint passed, deployed to Forever. |
| `[x]` | M1-02 Define the localized vocabulary | AGENT | 2026-12-03: 20 templates, 150 words, five conjunctions and six categories in enUS and plPL. Nine Lua 5.1 tests and lint passed, deployed to Forever. |
| `[x]` | M1-03 Implement the protocol codec | AGENT | 2026-12-03: version-1 S/V/D/Z/L/G round trips, malformed input and size boundaries verified. All 13 Lua 5.1 tests and lint passed, deployed to Forever. |
| `[x]` | M1-04 Store signs, enforce limits and evict expired records | AGENT | 2026-12-03: verified placement and receiver limits, deterministic eviction, expiry and reload. All 25 Lua 5.1 tests and lint passed, deployed to Forever. |
| `[ ]` | M1-05 Apply votes, visibility and author deletions | AGENT+USER | |
| `[ ]` | M1-06 Add map queries and stable bucket digests | AGENT | |
| `[ ]` | M1-07 Verify data core and close M1 | AGENT+USER | |

## M0 tasks

| Status | Task | Type | Result / notes |
|---|---|---|---|
| `[x]` | M0-01 Create the repo and agent instructions | AGENT | 2026-12-01: repo created (GitHub + local), AGENTS.md, design spec, M0 plan. |
| `[x]` | M0-02 Lint tooling: `scripts/lint.ps1` | AGENT | 2026-12-01: portable luacheck v1.2.0 added; Waysigns clean in PowerShell 5.1, cache reuse verified (workspace commit `1e67283`). |
| `[x]` | M0-03 Dev install: `scripts/deploy-wow.ps1` | AGENT | 2026-12-01: marker-protected robocopy deploy added and tested in PowerShell 5.1; Waysigns deployed to Forever (workspace commit `7f3f729`). |
| `[x]` | M0-04 Declare and fetch the MVP libraries | AGENT | 2026-12-01: MVP libraries declared, fetched (Ace3 Release-r1403, HereBeDragons 2.18-release) and deployed; all load paths verified, lint clean. |
| `[x]` | M0-05 Command router and dev probe | AGENT | 2026-12-01: command router and nil-safe client probe added; capped history/error logging and read-only position shortcut verified with mocked APIs, lint clean, deployed. |
| `[x]` | M0-06 Map and minimap pin spike | AGENT | 2026-12-03: capped persistent test pins, reusable map/minimap frames and bounded nearest-pin distance sampling added; mocked checks and lint passed, deployed. S5/S6 client checks remain in M0-10. |
| `[x]` | M0-07 Settings panel and Addon Compartment spike | AGENT | 2026-12-03: Settings, Profiles and Addon Compartment wired; mocked checks and lint passed, deployed. S7 remains in M0-10. |
| `[x]` | M0-08 Hidden channel spike | AGENT | 2026-12-03: temporary channel controls, rate-limited pings and bounded diagnostics added; mocked checks and lint passed, deployed. Live S8–S10 evidence remains partial or pending. |
| `[x]` | M0-09 Lockdown watcher and throughput spike | AGENT | 2026-12-03: lockdown and AceComm burst diagnostics added; bundled-library tests with mocked WoW APIs and lint passed, deployed. Live S11/S12 evidence remains partial or pending. |
| `[x]` | M0-10 In-game session 1 (solo) and results | AGENT+USER | 2026-12-03: recorded Player A's checks and the available SavedVariables evidence. Guild, dungeon and network measurements remain open. |
| `[x]` | M0-11 Network test kit | AGENT | 2026-12-03: built and verified the Forever test ZIP and wrote the N1–N12 checklist. |
| `[x]` | M0-12 Automated network regression tests | AGENT | 2026-12-03: 16 Lua 5.1 checks passed with isolated clients and real Ace3. CI is configured. Live server observations can be gathered separately. |
| `[x]` | M0-13 Spike decisions and design update | AGENT+USER | 2026-12-03: user confirmed public-channel deferral. Updated the design with M3 routes and assigned the remaining live checks. |
| `[x]` | M0-14 Remove spike code and close M0 | AGENT | 2026-12-03: removed the spike code, passed lint and Lua 5.1 core tests, and deployed to Forever. User confirmed slash help without Lua errors after reload. |

## Blockers / notes

- M1-05 needs user decisions on conflicting votes and replay after vote-based removal.
- M1-04 applies the 30-second local cooldown and 20-sign character limit to
  placement. Incoming signs are checked against the author's stored records and
  rejected if their placement timestamp is ahead of server time.
- M0-14: the user confirmed `/reload` followed by `/waysigns` printed help
  without a Lua error. SHA256 matched all 60 deployed files.
- The public channel is deferred to M6 or later. Reach between players and
  channel throughput still need live evidence from the N1–N12 checklist.
  M3 covers party/raid, guild and whisper, and verifies sender identity, real
  delivery, lockdown and throughput on those routes.
- M0-11 test ZIP: `..\.cache\release\Waysigns-test\Waysigns-test-8dc364c.zip`.
  The BigWigs packager staged revision `8dc364c`. The archive uses the existing
  MVP libraries from the local deployment. Lint passed. All 62 TOC/XML load
  paths match the source and the installed Forever copy. The ZIP excludes docs
  and Git metadata. See `docs/spikes/network-test.md` for the network session.
- M0-09 adds `/waysigns spike lock test` and `/waysigns spike burst` (up to 50
  records or one 600-byte record). `global.dev.lock` keeps 200 observations and
  records command sends skipped during lockdown. `global.dev.burst` keeps 20 send
  batches and 50 receive batches with sequence numbers, byte counts and timings.
  The burst queue guard is verified with AceComm minor 14 and ChatThrottleLib 32.
  It pauses queued WaysignsB packets during lockdown and resumes them afterward.
  Integration checks with the bundled libraries verified the 50-record cap,
  three-chunk reassembly, queue pausing and replay, and missing API/event handling.
  All 62 load paths match the deployment. S11/S12 still need client evidence.
- M0-08 adds `/waysigns spike chan` (join, leave, name, ping, auto, quiet and status)
  and `/waysigns spike ping` (party, raid, guild and whisper). The channel defaults
  to `WaysignsDev1`. `global.dev.chan` records raw API results, channel snapshots,
  and up to 100 notices, 200 send attempts and 500 received messages. Mocked checks
  covered event argument order, delayed chat-window removal, the 10-ping and 30 s
  limits, the lockdown gate and all history caps. All 61 load paths match the deployment.
- M0-07 adds `/waysigns spike options`, a test toggle, a Profiles subcategory and a
  Compartment click log capped at 10. `global.dev.settings` records the category IDs and
  the last opening path. The mock verified native opening, the AceConfig fallback, combat
  deferral by retry, toggle persistence and the click cap. All 60 load paths match the
  deployed copy. S7 needs the M0-10 client test.
- M0-06 adds `/waysigns spike pin [label]`, `/waysigns spike pins clear` and
  `/waysigns spike dist` (toggle, 0.5 s, auto-stop after 60 s). `global.dev.pins` keeps
  10 pins with C_Map/HBD position evidence and registration results; `global.dev.dist`
  keeps 120 nearest-pin samples. Map and minimap use separate reusable 16x16 frames
  (at most 20), restored on enable; clearing pins or disabling stops the ticker.
  Mocked checks cover signatures, caps, pooling, tooltips, nearest distance, timer
  lifecycle, reload restoration and unavailable/failing APIs. Lua 5.1 lint is clean;
  all 59 TOC/XML paths exist and all 63 deployed files match source SHA256.
  S5/S6 remain unverified in the client until M0-10. Later spikes can extend
  `ns.dev.spikes` without replacing the `/waysigns spike` dispatcher.
- M0-05 adds `/waysigns probe [label]` (last 20 snapshots in `global.dev.probes`) and
  `/waysigns probe pos` (no SavedVariables writes). Error history is capped at 50 strings
  of 512 bytes, labels at 128 bytes. Mocked behavioral checks passed using the lint tool's
  Lua 5.4 runtime; Lua 5.1 lint is clean. Actual client/API results remain pending M0-10.
  The updated TOC/XML chain contains 58 existing paths, including both new dev files.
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
