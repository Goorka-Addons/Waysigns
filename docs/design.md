# Waysigns - design spec

Condensed, agent-facing version of the design document *"Waysigns - design document i plan
implementacji"* v1.0 (2026-12-01, Polish PDF, kept outside the repo). Sections marked
**(verify in M0)** are assumptions that the M0 spikes must confirm or correct. When a spike
changes an assumption, update this file in the same task and note it in
`docs/spikes/M0-results.md`.

## 1. Vision

"Leave a mark for the next traveler." A player places a **sign** at their current position.
The sign carries a short message built only from templates and a fixed vocabulary
(e.g. "Warning: elite patrol ahead"). Other players with the addon see it on the world map
and minimap and get a small notification when they walk past. Players rate signs as helpful or
unhelpful; ratings decide how long a sign lives and whether it is shown.

Target: **WoW: Forever** (`## Interface: 16001`, mainline API with Midnight-style
restrictions). Open world only. No server: signs spread between players through addon
messages and are stored locally.

### Pillars

| Pillar | In practice |
|---|---|
| Safe content | A message is always template + vocabulary words. No free text, so no insults, gold-seller ads or spoilers. |
| Language-free | We transmit template/word IDs, not text. Every client renders the sign in its own locale. |
| Social curation | Helpful/unhelpful votes extend or shorten sign lifetime and hide weak content. No central server. |
| Lightweight | Zero cost in combat, frugal bandwidth, hard caps on memory and SavedVariables. |
| Respect the game UI | Discreet by default: map pins and a small toast. No screen-blocking popups. Everything can be turned off. |

## 2. MVP scope (v0.9 beta)

| Feature | MVP | Later |
|---|---|---|
| Composer: template, word, optional conjunction + second template/word, category, live preview | yes | |
| World map pins with tooltip (text, score, age, author) and right-click menu | yes | |
| Minimap pins | yes (option, default on) | |
| Proximity toast (configurable radius) with vote buttons | yes | |
| Votes, hide sign, block author, minimum score threshold | yes | |
| Sync: party/raid, guild, hidden public channel, whispers | yes | |
| Sign book: my signs, nearby, network diagnostics, blocks | yes | |
| Settings (Settings API via AceConfig), `/waysigns`, Addon Compartment button | yes | |
| Locales: enUS (base), plPL | yes | deDE, frFR, esES, ruRU via CurseForge |
| Help beacons ("Helping Hand") | | v1.1 |
| TomTom arrow to a sign | | v1.1 |
| Death signs / danger heatmap ("Dread Map", Hardcore) | | v1.2 |
| Sign packs: text export/import, starter pack | | v1.3 |

## 3. Vocabulary

- Own templates and words in WoW setting. Do not copy phrase lists from other games.
- Every entry has a **stable numeric ID**. New entries are appended only; IDs are never
  renumbered or reused.
- A sign has 1 or 2 parts joined by a conjunction: `t1 + w1 [+ j + t2 + w2]`.
- Start size: about 20 templates and 150 words.
- Example templates: `1 Warning: {X}`, `2 {X} ahead`, `3 Try: {X}`, `4 Here is {X}`,
  `5 {X} needed`, `6 Don't go without: {X}`, `7 Is this {X}?`, `8 Look for {X} nearby`,
  `9 Shortcut: {X}`, `10 Praise {X}!`, `11 {X} respawns soon`, `12 Quest: turn in at {X}`.
- Word groups: threats (elite patrol, rare, ambush, fall, PvP gank, respawn, Horde/Alliance
  player), places (shortcut, cave, bridge, path up, hideout, campfire, chest), resources (herb,
  ore vein, fishing spot, book, blueprint, vendor), tactics (group up, crowd control, run,
  bait, rest), characters/classes (warrior, priest, Skyborne, cook...), emotions (calm,
  patience, courage, victory, pain).
- Conjunctions: so, but, and then, or, therefore.
- Sign categories (pin icon + color): Danger, Secret/Treasure, Route, Quest, Praise, Humor.

## 4. UX rules

Placing a sign:
- Key binding ("Write a Waysign"), Addon Compartment button, or `/waysigns write`.
- Composer window; position is captured at the moment of clicking "Place sign".
- Allowed only in the open world (no position in instances), not in combat, 1 sign per 30 s,
  max 20 active signs per character (the oldest expires when exceeded).

Discovering signs:
- World map: rune-shaped pin in category color. Tooltip: text, score (+12), age
  ("3 days ago"), author. Right click: helpful, unhelpful, hide, block author, waypoint.
- Minimap: small pins (option, default on).
- Proximity (default 25 yards): discreet bar at the top of the screen with the text and two
  vote buttons, fades after 8 s, optional quiet sound, each sign shown once per session.
- In combat toasts are suspended and shown after `PLAYER_REGEN_ENABLED` if the player is
  still within the radius.

Sign book (`/waysigns`): tabs **My signs**, **Nearby**, **Network** (known signs, peers this
session, channel state, send queue), **Blocks**.

## 5. Sign lifecycle and moderation (start values, tune in alpha)

| Rule | Value |
|---|---|
| Lifetime of a new sign | 14 days |
| Net vote bonus | +1 day per net positive vote, max 60 days |
| Local hide | net score <= -3: not shown and not forwarded |
| Removal | net score <= -5, or a tombstone from the author |
| Per-author limits (receiver side) | max 5 signs per map, 30 total, 1 per 30 s |
| Store limits | 300 signs per map, 5000 total; evict lowest score and oldest first |
| Votes | 1 vote per character per sign (character hash), max 64 stored votes per sign |

Authenticity: the author field counts as verified only when the record came directly from the
author (`CHAT_MSG_ADDON` sender == author). Forwarded records are flagged as forwarded.
Tombstones are accepted only from the author. Remaining spoofing risk is acceptable because the
content comes from the vocabulary anyway.

## 6. Architecture

| Module | Responsibility |
|---|---|
| `Core.lua` | AceAddon object, AceDB defaults, migrations, slash command, module registration, Addon Compartment. |
| `Modules/Vocab.lua` | Template, word and conjunction tables (IDs only). Text rendering via AceLocale. ID validation. |
| `Modules/Codec.lua` | Serialize a record to a compact string (<= 255 bytes) and back. Format version. Rejects corrupt data. |
| `Modules/Store.lua` | Signs bucketed per `uiMapID`, TTL, limits, eviction, votes, tombstones, bucket digest, spatial queries (signs within radius). |
| `Modules/Channel.lua` | Join the hidden channel after a delay, hide it from chat frames, observe messaging lockdown (queue), feature detection. |
| `Modules/Comms.lua` | Addon prefix, AceComm (chunking), priority queues, per-sender limits, message type dispatch. |
| `Modules/Sync.lua` | Digest announcements, reply suppression, whisper reconciliation sessions, propagation of new signs and votes. |
| `UI/*` | Composer, world map pins, minimap pins (HereBeDragons-Pins), proximity toast, sign book, options (AceConfig -> Settings). |

Transport stack: AceComm + ChatThrottleLib -> PARTY / RAID / GUILD / CHANNEL / WHISPER.

### Repository layout and TOC order

```
Waysigns/
  Waysigns.toc          ## Interface: 16001, ## SavedVariables: WaysignsDB
  embeds.xml            LibStub, CallbackHandler, Ace3 (Addon, Event, DB, DBOptions, Console,
                        Comm, Timer, Locale, GUI, Config), HereBeDragons-2.0 (+Pins)
  Locales/enUS.lua      base locale (AceLocale default)
  Locales/plPL.lua
  Core.lua
  Modules/Vocab.lua Modules/Codec.lua Modules/Store.lua
  Modules/Channel.lua Modules/Comms.lua Modules/Sync.lua
  UI/Composer.lua UI/MapPins.lua UI/Minimap.lua UI/Toast.lua UI/Book.lua UI/Options.lua
  tests/                pure Lua 5.1 tests run outside the game (ignored by .pkgmeta)
  docs/                 design, plans, spike results (ignored by .pkgmeta)
```

TOC order: `embeds.xml`, locales, `Core.lua`, modules (Vocab, Codec, Store, Channel, Comms,
Sync), UI.

## 7. Data model (SavedVariables)

```lua
WaysignsDB = { -- AceDB
  global = {
    version = 1,                          -- migrations in OnInitialize
    signs   = { [uiMapID] = { [id] = Sign } },
    tombs   = { [id] = deletedAt },       -- 30 days retention
    blocked = { ["Name Suffix"] = true },
    hidden  = { [id] = true },
  },
  char    = { mine = { id, ... }, voted = { [id] = 1 | -1 }, lastPlaced = ts },
  profile = { channels = { party = true, guild = true, public = true }, minimap = true,
              radius = 25, minScore = -2, showAuthor = true, sound = false },
}

Sign = {
  id = "k3f9a0qz", a = "Ana Forever",           -- id and author (verify name format in M0)
  m = 1437, x = 512, y = 388,                   -- uiMapID, x/y in per-mille of map coords
  c = 1, t1 = 2, w1 = 14, j = 0, t2 = 0, w2 = 0, -- category, templates, words, conjunction
  ts = 1764590000,                              -- GetServerTime()
  up = { ["h7Gk2"] = 1 }, dn = {},              -- vote sets (voter hash)
  v = false,                                    -- author verified
}
```

- Sign ID: 8 base36 characters from a hash of author + timestamp + counter.
- Position in per-mille of map coordinates (a few yards of precision in a typical zone).
- Time from `GetServerTime()`, independent of the client clock.
- During M0 only, spike code may write diagnostics to `WaysignsDB.global.dev`. This key is
  removed when M0 closes. No migration is needed because nothing has been released yet.

## 8. Network protocol

Addon prefix: `Waysigns` (max 16 chars). Fields separated by `;`. Field 1 = type,
field 2 = protocol version. A SIGN record is about 70 bytes.

| Type | Channel | Format | Purpose |
|---|---|---|---|
| `Z` digest | CHANNEL, GUILD | `Z;1;map;count;hash` | Every 5 min and on zone change: "I have N signs for map M, hash H". |
| `L` list | WHISPER | `L;1;map;id,id,...` (chunked) | Reply from a peer with a different hash: IDs in the bucket. |
| `G` get | WHISPER | `G;1;id,id,...` | Request missing records. |
| `S` sign | any | `S;1;id;author;map;x;y;c;t1;w1;j;t2;w2;ts` | New sign (broadcast) or reply to `G`. |
| `V` vote | any | `V;1;id;+\|-;voterHash` | Vote. Receiver merges vote sets (union). |
| `D` delete | any | `D;1;id;ts` | Tombstone. Accepted only from the author. |

Sync (anti-entropy with reply suppression):
1. Player A enters a zone and announces `Z` for the map on the channel/guild.
2. Peer B with a different hash waits a random 1-6 s. If another peer answers A first, B gives up.
3. B whispers `L`; A and B exchange `G` / `S` (priority BULK, ChatThrottleLib).
4. Limit: 1 session per peer pair per map per 10 min; only the current and neighbouring zones.

- Bucket hash: XOR of 32-bit hashes of (id + vote count) of all visible signs of the map
  (`bit` library). The same set gives the same hash.
- New signs and votes are sent immediately (priority NORMAL) to party, guild and the public
  channel. Reconciliation uses BULK.
- Lockdown **(verify in M0)**: before each send check `C_ChatInfo.InChatMessagingLockdown()`
  (if it exists) and listen to `ADDON_RESTRICTION_STATE_CHANGED`. During lockdown messages are
  queued and sent afterwards. Both names come from a single source.

### Channels

| Channel | Use | Notes |
|---|---|---|
| PARTY / RAID | New signs and votes, sync with the group | Always available outside lockdown |
| GUILD | New signs, digests, sync | Works even with few users |
| Hidden channel (e.g. `WaysignsNet`) | Public network: digests, new signs | `JoinTemporaryChannel` a few seconds after login, removed from chat frames. Channels are faction-split. Reach in Forever (no realms) **(verify in M0)**. Can be disabled in options. |
| WHISPER | 1:1 reconciliation sessions | Does not spam public channels |

## 9. API dependencies **(verify in M0)**

| Need | API |
|---|---|
| Player position | `C_Map.GetBestMapForUnit`, `C_Map.GetPlayerMapPosition`; distances via HereBeDragons-2.0 |
| World map pins | HereBeDragons-Pins-2.0 `AddWorldMapIconMap`, or native `WorldMapFrame:AddDataProvider` + `MapCanvasDataProviderMixin` / `MapCanvasPinMixin` |
| Minimap pins | HereBeDragons-Pins-2.0 |
| Comms | `C_ChatInfo.RegisterAddonMessagePrefix`, `C_ChatInfo.SendAddonMessage` via AceComm, `CHAT_MSG_ADDON`; `JoinTemporaryChannel`, `GetChannelName` |
| Time | `GetServerTime()` |
| Settings | Settings API through `AceConfigDialog:AddToBlizOptions` |
| Tooltips / links | `GameTooltip`; quest links via `GetQuestLink` or `C_QuestLog` (beacons, v1.1) |

Known Forever pitfalls: no `GetSpellInfo` / `GetItemInfo` globals (use `C_Spell` / `C_Item`
if needed at all), `InterfaceOptions_AddCategory` replaced by Settings, reported AceDB issue
with unknown `GetCurrentRegion()` (use latest Ace3, test in M0), Addon Compartment needs a
global function (allowed exception, name prefixed `Waysigns_`). One source says trial and
Veteran accounts cannot send addon messages.

## 10. Performance budget

- Proximity ticker every 0.5 s, only out of combat and outside instances. Checks only the
  current map bucket (<= 300 signs), no table creation in the loop.
- Map pins refreshed only when the map opens or the bucket changes. Pins recycled from a pool.
- Bandwidth: a record is ~70 B. ChatThrottleLib enforces limits; sync sends at most 20 records
  per session at once.
- SavedVariables: 5000 signs is ~1 MB. Compact on `PLAYER_LOGOUT`, purge expired on login.
- Target: < 0.1 ms average per frame and < 3 MB addon memory (shown by `/waysigns stats`).

## 11. Milestones

Estimates in focused working days with an AI agent. Every milestone ends with clean luacheck,
local commits in this repo and a short in-game test.

| ID | Scope | Days | Done when |
|---|---|---|---|
| M0 | Setup and spikes: scaffold, tooling, libraries, in-game spikes (hidden channel join/hide/send/reach between two players, lockdown API, map pins, HereBeDragons on Forever, AceDB region key, settings, compartment). | 2 | Spike results in `docs/spikes/M0-results.md`. Go/no-go for the public channel. |
| M1 | Data core: Vocab (IDs, AceLocale enUS/plPL), Codec, Store (buckets, TTL, limits, eviction, votes, tombstones, digest), DB migrations, Lua 5.1 tests in `tests/`. | 3 | Tests pass: codec round-trip, limits, eviction, stable hash for the same set. |
| M2 | Composer and display: composer, map pins with tooltip and menu, minimap, proximity toast, binding, combat queueing. | 4 | A locally placed sign is visible on map, minimap and toast after `/reload`. |
| M3 | Network: Comms (prefix, AceComm, per-sender limits, validation), Channel (join, hide, lockdown queue), broadcast S/V/D, Sync (Z/L/G, suppression, sessions). | 5 | Two accounts: sign and vote arrive via party, guild and channel. Missing signs sync after a zone change. |
| M4 | Moderation and options: votes in UI, hiding, blocks, visibility threshold, sign book, AceConfig -> Settings, `/waysigns`, Addon Compartment. | 3 | All options work and survive `/reload`. A blocked author disappears. |
| M5 | Polish: category icons, sound, texts, memory/CPU profiling, README, CHANGELOG, CurseForge description, screenshots. | 3 | Performance targets met, luacheck clean. |
| M6 | Closed alpha: 3-6 players (guild), a week of play, tune limits and TTL, fixes. | 1 + a week | No BugSack errors, stable network, no throttling disconnects. |
| M7 | Public beta: tag `v0.9.0-beta1`, release via `release.yml`. The user creates the tag and pushes; the agent prepares CHANGELOG and commands. | - | File on CurseForge (Forever flavor). |

## 12. In-game test scenarios (reference for later milestones)

| # | Scenario | Expected |
|---|---|---|
| 1 | `/reload`, `/waysigns` | Book opens. No errors (`/console scriptErrors 1` or BugSack). |
| 2 | Place a sign in Elwynn Forest, open the map | Pin at the spot, tooltip in client language. |
| 3 | Walk 100 yards away and come back | Toast appears once within 25 yards. |
| 4 | Enter combat next to a sign | No toast in combat; toast after combat if still in range. |
| 5 | Two accounts in party: A places a sign | B sees it within seconds. B's vote changes the score for A. |
| 6 | B offline, A places 3 signs, B logs in in that zone | After the digest B pulls the 3 signs. |
| 7 | Enter a dungeon | Composer blocked with a message. No sends in encounter; queue flushed after leaving. |
| 8 | Block an author | Their signs disappear and are not forwarded. |
| 9 | deDE client on account B | The same sign renders in German (fallback enUS). |
| 10 | 5000+ signs (debug generator) | Eviction works, SavedVariables size fine, no FPS drop. |

## 13. Risks (summary)

| Risk | Impact | Mitigation |
|---|---|---|
| Network effect: few users at launch | High | Value from day one in guild and party; gossip keeps signs alive; language-free single network; starter pack (v1.3); promotion. |
| Hidden channel unavailable or limited in Forever | Medium | M0 spike. Fallback: guild, party, whispers. Channel can be disabled. |
| Throttling / disconnects from too many messages | Medium | ChatThrottleLib, BULK priority, reply suppression, session limits, hard record caps. |
| Spam and trolling | Low | Vocabulary only, votes, per-author limits, blocks, threshold, no forwarding of low-score signs. |
| API / restriction changes by Blizzard | Medium | Feature detection, lockdown queue, open world only, quick fixes. |
| Author spoofing | Low | "Author verified" flag, tombstones only from the author, vocabulary content. |
| SavedVariables growth | Low | 300/map and 5000 total caps, TTL, compaction. |
| A similar addon appears | Medium | Ship the beta fast (target: before Hardcore launch). |
