# Waysigns - design spec

Condensed, agent-facing version of the design document *"Waysigns - design document i plan
implementacji"* v1.0 (2026-12-01, Polish PDF, kept outside the repo). The client
observations behind the M0 decisions are recorded in `docs/spikes/M0-results.md`.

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
| Sync: party/raid, guild, whispers | yes | |
| Hidden public channel | | Revisit in M6 after a two-player Forever test |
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
session, transport status, send queue), **Blocks**.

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

Authenticity: the author field counts as verified only when the `CHAT_MSG_ADDON` sender
matches the author under the identity mapping verified in M3. Forwarded records are flagged as forwarded.
Tombstones are accepted only from the author. Remaining spoofing risk is acceptable because the
content comes from the vocabulary anyway.

## 6. Architecture

| Module | Responsibility |
|---|---|
| `Core.lua` | AceAddon object, AceDB defaults, migrations, slash command, module registration, Addon Compartment. |
| `Modules/Vocab.lua` | Template, word and conjunction tables (IDs only). Text rendering via AceLocale. ID validation. |
| `Modules/Codec.lua` | Serialize a record to a compact string (<= 255 bytes) and back. Format version. Rejects corrupt data. |
| `Modules/Store.lua` | Signs bucketed per `uiMapID`, TTL, limits, eviction, votes, tombstones, bucket digest, spatial queries (signs within radius). |
| `Modules/Comms.lua` | Addon prefix, AceComm (chunking), priority queues, messaging lockdown, per-sender limits, message type dispatch. |
| `Modules/Sync.lua` | Digest announcements, reply suppression, whisper reconciliation sessions, propagation of new signs and votes. |
| `UI/*` | Composer, world map pins, minimap pins (HereBeDragons-Pins), proximity toast, sign book, options (AceConfig -> Settings). |

Transport stack: AceComm + ChatThrottleLib -> PARTY / RAID / GUILD / WHISPER.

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
  Modules/Comms.lua Modules/Sync.lua
  UI/Composer.lua UI/MapPins.lua UI/Minimap.lua UI/Toast.lua UI/Book.lua UI/Options.lua
  tests/                pure Lua 5.1 tests run outside the game (ignored by .pkgmeta)
  docs/                 design, plans, spike results (ignored by .pkgmeta)
```

TOC order: `embeds.xml`, locales, `Core.lua`, modules (Vocab, Codec, Store, Comms,
Sync), UI.

## 7. Data model (SavedVariables)

```lua
WaysignsDB = { -- AceDB
  global = {
    version = 1,                          -- migrations in OnInitialize
    signs   = { [uiMapID] = { [id] = Sign } },
    tombs   = { [id] = deletedAt },       -- 30 days retention
    blocked = { [authorKey] = true },
    hidden  = { [id] = true },
  },
  char    = { mine = { id, ... }, voted = { [id] = 1 | -1 }, lastPlaced = ts },
  profile = { channels = { party = true, guild = true }, minimap = true,
              radius = 25, minScore = -2, showAuthor = true, sound = false },
}

Sign = {
  id = "k3f9a0qz", a = authorKey,              -- id and opaque author key
  m = 1437, x = 512, y = 388,                   -- uiMapID, x/y in per-mille of map coords
  c = 1, t1 = 2, w1 = 14, j = 0, t2 = 0, w2 = 0, -- category, templates, words, conjunction
  ts = 1764590000,                              -- GetServerTime()
  up = { ["h7Gk2"] = 1 }, dn = {},              -- vote sets (voter hash)
  v = false,                                    -- author verified
}
```

- Sign ID: 8 base36 characters from a hash of author + timestamp + counter.
- Store `a` as an opaque author key. M3 confirms how to derive and compare keys and
  address whispers using live sender labels and accepted targets. The solo
  `CHANNEL` self-echo used the two `UnitFullName("player")` values joined by a space.
- Position in per-mille of map coordinates (a few yards of precision in a typical zone).
- Time from `GetServerTime()`, independent of the client clock.
- Start with AceDB's shared `Default` profile. Per-character state stays in `char`.
- M0 diagnostics use `WaysignsDB.global.dev`. M0-14 clears that key on initialization.

## 8. Network protocol

Addon prefix: `Waysigns` (max 16 chars). Fields separated by `;`. Field 1 = type,
field 2 = protocol version. A SIGN record is about 70 bytes.

| Type | Channel | Format | Purpose |
|---|---|---|---|
| `Z` digest | PARTY / RAID, GUILD | `Z;1;map;count;hash` | Every 5 min and on zone change, announce the map bucket count and hash. |
| `L` list | WHISPER | `L;1;map;id,id,...` (chunked) | Reply from a peer with a different hash: IDs in the bucket. |
| `G` get | WHISPER | `G;1;id,id,...` | Request missing records. |
| `S` sign | any | `S;1;id;author;map;x;y;c;t1;w1;j;t2;w2;ts` | New sign (broadcast) or reply to `G`. |
| `V` vote | any | `V;1;id;+\|-;voterHash` | Vote. Receiver merges vote sets (union). |
| `D` delete | any | `D;1;id;ts` | Tombstone. Accepted only from the author. |

Sync (anti-entropy with reply suppression):
1. Player A enters a zone and announces `Z` for the map through available, enabled group and guild routes.
2. Peer B with a different hash waits a random 1-6 s. If another peer answers A first, B gives up.
3. B whispers `L`; A and B exchange `G` / `S` (priority BULK, ChatThrottleLib).
4. Limit: 1 session per peer pair per map per 10 min; only the current and neighbouring zones.

- Bucket hash: XOR of 32-bit hashes of (id + vote count) of all visible signs of the map
  (`bit` library). The same set gives the same hash.
- New signs, votes and tombstones use NORMAL priority on enabled group and guild
  routes. Reconciliation uses BULK.
- Check `C_ChatInfo.InChatMessagingLockdown()` before each send and listen for
  `ADDON_RESTRICTION_STATE_CHANGED`. Both were observed outdoors in Forever. Keep
  pending sends queued when messaging is restricted or the API state is unreadable.
  Recheck before resuming, including packets already queued by ChatThrottleLib.
  M3 must verify the live instance and encounter transitions.

### Channels

| Channel | Use | Notes |
|---|---|---|
| PARTY / RAID | Broadcast records and digests to the current group | Use the applicable route when grouped. M3 validates delivery. |
| GUILD | Broadcast records and digests to guild peers | Requires guild membership. M3 validates delivery. |
| WHISPER | 1:1 reconciliation sessions | M3 validates delivery and accepted target formats. |

Public-channel activation is deferred. M6 is the first review point for cross-zone
reach, client visibility and burst delivery, using the N1–N12 checklist. Choose a
production channel name and supported sync scope if that review approves activation.

## 9. API dependencies

| Need | API |
|---|---|
| Player position | The open-world spike used `C_Map.GetBestMapForUnit` and `C_Map.GetPlayerMapPosition`, with distances from HereBeDragons-2.0. M2 verifies instance behavior and explicitly blocks placement in instances. |
| World map and minimap pins | HereBeDragons-Pins-2.0. Both pin types, tooltips and reload persistence passed the solo check. |
| Comms | `C_ChatInfo.RegisterAddonMessagePrefix`, `C_ChatInfo.SendAddonMessage` via AceComm, and `CHAT_MSG_ADDON`. M3 validates the MVP routes and actual server throughput. |
| Time | `GetServerTime()` |
| Settings | Register with `AceConfigDialog:AddToBlizOptions`, open via `Settings.OpenToCategory`, and use AceDBOptions for Profiles. |
| Addon Compartment | Register the `Waysigns_OnAddonCompartmentClick` callback when the production entry is added. |
| Tooltips | `GameTooltip` for sign pins. Quest-link API checks belong to the v1.1 beacon work. |

### M0 decisions

- Use HereBeDragons for position and distance and HereBeDragons-Pins for both maps.
  The solo client check covered placement, reload and a walk test.
- Use AceConfig and the tested Settings and Addon Compartment integration. The
  bundled Ace3 initialized successfully with the shared `Default` profile on Forever.
- The solo public-channel check confirmed join, removal from chat windows using
  `ChatFrame_RemoveChannel`, and self-echo. M3 delivers the group, guild and whisper
  routes. M6 reviews the public channel and gathers account restriction evidence.
- Keep the initial 5-minute digest interval, 10-minute per-pair session limit and
  20-record batch cap. M3 checks real delivery and timing, and M6 tunes the limits
  during the closed alpha.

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
| M0 | Setup and spikes: scaffold, tooling, libraries, solo Forever checks and simulated two-client networking. | 2 | Spike results and public-channel decision in `docs/spikes/M0-results.md`. |
| M1 | Data core: Vocab (IDs, AceLocale enUS/plPL), Codec, Store (buckets, TTL, limits, eviction, votes, tombstones, digest), DB migrations, Lua 5.1 tests in `tests/`. | 3 | Tests pass: codec round-trip, limits, eviction, stable hash for the same set. |
| M2 | Composer and display: composer, map pins with tooltip and menu, minimap, proximity toast, binding, combat queueing. | 4 | A locally placed sign is visible on map, minimap and toast after `/reload`. |
| M3 | Network: Comms (AceComm, validation, lockdown queue), group and guild broadcast S/V/D, and Sync (Z/L/G and whisper reconciliation). | 5 | Two accounts verify group and guild broadcasts and whisper recovery after a zone change. Verify remote identity, instance lockdown and throughput in Forever. |
| M4 | Moderation and options: votes in UI, hiding, blocks, visibility threshold, sign book, AceConfig -> Settings, `/waysigns`, Addon Compartment. | 3 | All options work and survive `/reload`. A blocked author disappears. |
| M5 | Polish: category icons, sound, texts, memory/CPU profiling, README, CHANGELOG, CurseForge description, screenshots. | 3 | Performance targets met, luacheck clean. |
| M6 | Closed alpha: 3-6 players (guild), a week of play, tune limits and TTL, fixes. Revisit the public channel after the live checks. | 1 + a week | No BugSack errors, stable network, no throttling disconnects. Record the public-channel review. |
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
| Hidden channel unavailable or limited in Forever | Medium | Group, guild and whispers in M3. Review public reach and throughput in M6. |
| Throttling / disconnects from too many messages | Medium | ChatThrottleLib, BULK priority, reply suppression, session limits, hard record caps. |
| Spam and trolling | Low | Vocabulary only, votes, per-author limits, blocks, threshold, no forwarding of low-score signs. |
| API / restriction changes by Blizzard | Medium | Feature detection, lockdown queue, open world only, quick fixes. |
| Author spoofing | Low | "Author verified" flag, tombstones only from the author, vocabulary content. |
| SavedVariables growth | Low | 300/map and 5000 total caps, TTL, compaction. |
| A similar addon appears | Medium | Ship the beta fast (target: before Hardcore launch). |
