# AGENTS.md - Waysigns

Instructions for AI coding agents working in this repository.

This repo is ONE World of Warcraft addon, released to CurseForge. It lives inside the
`WowAddonsDev` workspace (`../AGENTS.md` holds the full workspace conventions). When that
file is available, read it first. For Waysigns-specific matters this file wins; for
everything else the workspace file wins.

Waysigns lets players leave template-based signs in the open world that other players with the
addon see on their map. The full spec is in `docs/design.md`.

## 1. Work is done in small planned tasks

This project is built task by task. **One agent run = exactly one task.** The plan lives in
`docs/plan/`:

| File | Purpose |
|---|---|
| `docs/plan/STATE.md` | **Start here.** Current milestone, the next task, status of every task, open blockers. |
| `docs/plan/M0.md` (later `M1.md`, ...) | Detailed task specs for a milestone: goal, steps, acceptance criteria, commit message. |
| `docs/plan/README.md` | Milestone overview and conventions for writing new plans. |
| `docs/design.md` | Product and technical spec (data model, protocol, limits, architecture). |
| `docs/spikes/` | Results of in-game experiments (M0). |

### Task protocol (follow it every time)

1. **Orient.** Read `docs/plan/STATE.md`. The task to do is the one under **Next task**.
   Read its full spec in the milestone file and the `docs/design.md` sections it points to.
   If the user named a different task explicitly, do that one instead.
2. **Pre-flight checks.**
   - `git -C <repo> status` must be clean in every repo the task touches (Waysigns and, for
     workspace tasks, the workspace root). If not, stop and ask the user.
   - Every task listed under *Depends on* must be `[x]` in `STATE.md`. If not, stop and ask.
   - If the task is marked `[~]` (started earlier, interrupted), inspect what exists and
     continue from there.
3. **Do only this task.** Stay inside its scope and *Files* list. If you find extra work
   (a bug, a missing piece, a better idea), do not do it: add a new task to the milestone
   file (number it after the current one, e.g. `M0-07a`) and to `STATE.md`, and mention it in
   your report. If something in the spec is unclear or seems wrong, **ask the user** before
   guessing.
4. **Verify.** Run every check in the task's *Acceptance criteria*. Standard checks once the
   tooling exists:
   - `..\scripts\lint.ps1 -Name Waysigns` (luacheck, zero warnings). From M0-02 on.
   - Every `.lua`/`.xml` file is in the TOC in load order; `.pkgmeta` externals and
     `embeds.xml` match.
   - If addon files changed: `..\scripts\deploy-wow.ps1 -Name Waysigns` (copies the addon
     into the game). From M0-03 on.
   You cannot run the game. Never claim something "works in game" unless the user confirmed it.
5. **Update the plan.** In `STATE.md`: mark the task `[x]` with today's date and a one-line
   result, set **Next task** to the next `[ ]` task whose dependencies are met, and update
   *Blockers / notes*. If the task produced findings that change later tasks, edit those
   task specs too.
6. **Commit.** Every task ends with at least one commit (see section 3). Workspace tasks
   commit in the workspace repo **and** commit the `STATE.md` update in this repo.
7. **Report in chat** (in Polish, the user's language) using the template below, then stop.
   Do not start the next task.

### Tasks that need the user in game (`AGENT+USER`)

Some tasks need the user (and sometimes a friend) to run tests in the game. In those tasks:
deploy the addon, give the user a numbered in-game checklist, wait for their answers in the
chat, then record the results and commit. If the user cannot test now, mark the task `[~]`
in `STATE.md` with what is still missing, commit that, and report what you are waiting for.

Spike code saves diagnostics to SavedVariables (`WaysignsDB.global.dev`). The game writes them
on `/reload` or logout to
`D:\Games\World of Warcraft\_forever_\WTF\Account\<ACCOUNT>\SavedVariables\Waysigns.lua`.
Read that file instead of asking the user to copy long output. Raw logs and files from other
players go to `D:\WowAddonsDev\.cache\waysigns-spike\` (gitignored) and are **never committed**.

**Privacy (public repo):** never write account names, BattleTags, character names, guild
names or a friend's details into committed files. Use "Player A" / "Player B".

### Chat report template

```
**Zadanie:** M0-0X - <title>  (status: zrobione | czeka na Ciebie | zablokowane)
**Co zrobiłem:** 2-5 punktów.
**Commity:** `<hash>` <message> (repo), ...
**Weryfikacja:** luacheck / spójność TOC / deploy / co sprawdził użytkownik.
**Potrzebuję od Ciebie:** kroki w grze albo decyzja (albo „nic”).
**Następne zadanie:** M0-0Y - <title> (zaznaczone w docs/plan/STATE.md).
```

## 2. Layout

| Path | Purpose |
|---|---|
| `Waysigns.toc` | Addon manifest. File name = folder name = repo name = `package-as`. |
| `embeds.xml` | Loads libraries from `Libs/`. Keep in sync with `.pkgmeta`. |
| `Core.lua` | AceAddon object, DB defaults, slash command. |
| `Dev/` | M0 only: spike/diagnostic code. Removed when M0 closes. |
| `docs/` | Spec, plans, spike results. Not packaged (`.pkgmeta` ignore). |
| `.pkgmeta` | BigWigs packager config: externals (libraries), ignore list, changelog. |
| `Libs/` | Gitignored. Generated by the packager or `../scripts/fetch-libs.ps1`. |
| `.github/workflows/` | `release.yml` (tag `v*` -> packager -> CurseForge), `lint.yml` (luacheck). |

## 3. Git

- Commit message: `<task id>: <imperative summary>` on the first line (max ~72 chars),
  then a short body (what and why, in-game test steps if relevant). Example:
  `M0-04: Add MVP libraries to .pkgmeta and embeds.xml`. Follow your harness's rules for
  attribution trailers.
- Find the commits of a task with `git log --grep "^M0-04"`.
- Commit locally only. **Never push, tag, create releases or change GitHub settings unless
  the user explicitly asks in this conversation.** Approval from an earlier task does not
  carry over.
- Workspace changes (`../scripts`, `../AGENTS.md`, `../workspace.json`) are committed in the
  workspace repo (`git -C ..`), never in this repo, and vice versa.
- Drive D: is exFAT. If git reports "dubious ownership", use `git -c safe.directory=* ...`.
  Do not change global git config.

## 4. Code rules

- Lua 5.1. Start every file with `local ADDON_NAME, ns = ...`. Use no globals except
  `WaysignsDB` (SavedVariables), `SLASH_WAYSIGNS1`, `BINDING_*` and the Addon Compartment
  function `Waysigns_OnAddonCompartmentClick`. luacheck must pass: add each new WoW global
  you read to `read_globals` in `.luacheckrc`.
- New `.lua`/`.xml` files must be listed in the TOC in load order.
- Files are UTF-8 **without BOM**. A BOM in the TOC breaks the first directive.
- Do not hand-edit `## Interface:`. The workspace runs `scripts/bump-interface.ps1`.
- The target is WoW: Forever (interface 16001). Use feature detection
  (`if C_Foo and C_Foo.Bar then`) rather than version checks. Do not assume an API exists
  because it exists in Retail or Classic: check it in M0 probe results
  (`docs/spikes/M0-results.md`), on <https://warcraft.wiki.gg> or ask the user to `/dump` it.
- Never call protected functions or modify secure frames in combat. Check `InCombatLockdown()`.
- Never send addon messages during messaging lockdown (see `docs/design.md` section 8).
- Player-facing text in English (enUS base) through AceLocale once `Locales/` exists.
  Code, comments, commits, README, CHANGELOG and docs in English.
- Never commit `Libs/` or `.release/`. Never commit secrets or API tokens.
- Add user-visible changes to `CHANGELOG.md` under `## Unreleased`.
