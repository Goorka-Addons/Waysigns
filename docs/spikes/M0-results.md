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
| S3 | Partial | Local identity was captured. The remote sender format and whisper target remain for M0-12. |
| S4 | Partial | C_Map and HereBeDragons reported open-world map 1456 and valid coordinates. Instance behavior remains untested. |
| S5 | Pass | Player A confirmed the pin checks. SavedVariables contain the test pin after reload. |
| S6 | Pass | Player A confirmed the walk test. The snapshot contains samples at 0.5-second intervals. |
| S7 | Pass | Player A confirmed the Settings and Compartment checks. The snapshot records main and Profiles category registration. |
| S8 | Partial | Player A reported the solo steps worked and the prefix registration returned 0. Join, visibility, send returns and self-echo are unverified in the saved snapshot. |
| S9 | Pending | Channel reach requires the two-player session. |
| S10 | Pending | Delivery by distribution requires the two-player session. The guild test was skipped. |
| S11 | Partial | The restriction event is valid and startup lockdown was false. Dungeon and encounter transitions remain untested. |
| S12 | Pending | The AceComm receiver registered. The snapshot has no burst timings or counts. |
| S13 | Pending | Account limitations remain for the two-player session. |

The probe found `Settings.OpenToCategory`, `ChatFrame_RemoveChannel` and
`C_ChatInfo.InChatMessagingLockdown`. It also found the addon message and encounter
events. Legacy `InterfaceOptions_AddCategory` and `GetAddOnMetadata` were absent.
Selected library versions were AceDB 40, AceConfigDialog 93, AceComm 14,
HereBeDragons 35 and HereBeDragons-Pins 17.
