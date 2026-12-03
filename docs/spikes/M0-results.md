# M0 spike results

## Session 1 (solo) — 2026-12-03

Player A reported that the tested steps worked. Guild and dungeon tests were skipped.
The saved snapshot is from Forever 1.60.1, build 71139. It contains open-world
probes, map and distance samples, Settings registration and startup diagnostics.
Channel join, ping and burst histories are absent from this snapshot.

| Spike | Status | Evidence and design impact |
|---|---|---|
| S1 | Pass | Addon loaded and the probes report library versions. The current bundles are suitable for continued testing. |
| S2 | Pass | The addon initialized AceDB and saved the probes. |
| S3 | Partial | Local identity was captured. The remote sender format and whisper target still need a live check. |
| S4 | Partial | C_Map and HereBeDragons reported open-world map 1456 and valid coordinates. Instance behavior remains untested. |
| S5 | Pass | Player A confirmed the pin checks. SavedVariables contain the test pin after reload. |
| S6 | Pass | Player A confirmed the walk test. The snapshot contains samples at 0.5-second intervals. |
| S7 | Pass | Player A confirmed the Settings and Compartment checks. The snapshot records main and Profiles category registration. |
| S8 | Partial | Player A reported the solo steps worked and the prefix registration returned 0. Join, visibility, send returns and self-echo are unverified in the saved snapshot. |
| S9 | Pending | Actual channel reach requires the two-player session. |
| S10 | Pending | Actual delivery by distribution requires the two-player session. The guild test was skipped. |
| S11 | Partial | The restriction event is valid and startup lockdown was false. Dungeon and encounter transitions remain untested. |
| S12 | Pending | The AceComm receiver registered. The snapshot has no burst timings or counts. |
| S13 | Pending | Account limitations still need a live check. |

The probe found `Settings.OpenToCategory`, `ChatFrame_RemoveChannel` and
`C_ChatInfo.InChatMessagingLockdown`. It also found the addon message and encounter
events. Legacy `InterfaceOptions_AddCategory` and `GetAddOnMetadata` were absent.
Selected library versions were AceDB 40, AceConfigDialog 93, AceComm 14,
HereBeDragons 35 and HereBeDragons-Pins 17.

## Automated network tests (M0-12)

All 16 tests passed locally in Lua 5.1.5. The fixture runs independent client
environments with Ace3 `Release-r1403`, including AceComm minor 14 and
ChatThrottleLib 32. It supplies the WoW APIs, events, time and routing rules.
The live statuses above remain based on evidence from Forever.

| Spike | Verified in the simulation | Remaining live evidence |
|---|---|---|
| S3 | Diagnostics preserve the supplied remote sender label and exact whisper target. | The actual remote label and accepted whisper target formats. |
| S8 | Async join, chat-frame removal, local channel IDs, own echo under the fixture's routing rules and a capped ping history. | Join, chat visibility, send returns and own echo recorded in the client. |
| S9 | Both directions, relog and manual rejoin, faction isolation under the fixture's rule, and a successful send with scoped delivery. | Reach by faction, zone and continent, and delivery after relog. |
| S10 | Party, raid, guild and whisper routes in both directions. Failed and unavailable sends are recorded. | Distribution availability, send returns and delivery in Forever. |
| S11 | Restriction events and encounter fallback, direct and automatic send gating, queued traffic pauses and resumes. | The conditions under which Forever changes lockdown state in an instance or encounter. |
| S12 | Both directions for 30 records over channel and whisper. A 600-byte record splits into three packets and reassembles. Throttling, duplicate records, queue invalidation and the 50-record cap are covered. | Server throughput, delays, delivery and disconnect behavior. |
| S13 | The fixture can return send errors. | Which account types face restrictions and what the client reports. |

The suite is now the prerequisite for M0-13. The live checklist remains available
for a session with a second player before enabling any feature that needs the
missing evidence.

## Follow-up solo diagnostics — 2026-12-03

A later SavedVariables snapshot adds the following live evidence from Player A.
The two-player observations remain open.

| Spike | Updated status | Observation |
|---|---|---|
| S2 | Pass | AceDB reported the shared `Default` profile. |
| S3 | Partial | Each self-echo sender matched the two values from `UnitFullName("player")` joined by a space. The second value differed from both realm-name APIs. Remote sender labels and whisper targets remain unverified. |
| S8 | Pass | `JoinTemporaryChannel` returned success. The channel had a local ID. After `ChatFrame_RemoveChannel`, all 10 inspected chat windows omitted it. Three successful `CHANNEL` sends each produced one matching self-echo. |
| S11 | Partial | `ADDON_RESTRICTION_STATE_CHANGED` fired outdoors. `C_ChatInfo.InChatMessagingLockdown()` returned `false` in the recorded observations. Instance and encounter transitions remain unverified. |

The snapshot contains no burst measurements. Cross-zone reach (S9), distribution
delivery (S10), throughput (S12) and account restrictions (S13) still need live
observations.

## Decision — 2026-12-03

**DEFER.** The user confirmed that M3 will support party/raid, guild and
whisper. Public-channel activation is deferred until a review in M6 or later.
S8 passed. S9 cross-zone reach and S12 channel throughput still need live
evidence. The simulator verifies addon behavior with fixture-defined routing.

- Use the N1–N12 checklist before deciding whether to activate the channel.
  Check both directions across zones on the same faction, record relog behavior,
  visibility and account limits, and verify 30-record channel bursts without
  disconnects. Revisit the production name and scope at that review.
- M2 uses HereBeDragons and HereBeDragons-Pins and checks placement in instances.
  M4 uses AceConfig, AceDBOptions and the Addon Compartment. Use the shared
  AceDB `Default` profile.
- M3 verifies remote sender labels, accepted whisper targets, distribution
  delivery, live messaging restrictions and throughput. Start with a
  20-record reconciliation cap, 5-minute digests and one session per peer pair
  per map per 10 minutes. Revisit the limits with closed-alpha measurements.

## Spike code reference

Commit `92a3c20fa4eef15019f3a0d3021d8bc3bb5a04fe` contains the last version of
`Dev/` and the automated network suite. To inspect them, run:

```sh
git show 92a3c20:Dev/ChannelSpike.lua
git show 92a3c20:tests/network.lua
```

For live testing, use the same M0 build on both clients. The archived
`Waysigns-test-8dc364c.zip` from M0-11 contains the spike commands required for
the N1–N12 checklist.
