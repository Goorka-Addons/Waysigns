# Waysigns two-player network test

Run this optional session when a second player is available. The [automated suite](../../tests/README.md)
runs regularly without WoW. Use the live session to observe Forever's routing, account restrictions
and encounter behavior.

Allow about 45 minutes. Player A is the tester who collects both logs. Player B
is the test partner. Start with two full accounts on the same faction in WoW:
Forever. Record Player B's account type for S13. If nobody tests a trial or
Veteran account, record those account types as untested.

## Setup

1. Player B moves any old `Waysigns` folder out of `_forever_\Interface\AddOns`
   and extracts the test ZIP there. Check that the TOC is at
   `_forever_\Interface\AddOns\Waysigns\Waysigns.toc`. Player A uses the
   deployed test build from the same revision.
2. Both run `/console scriptErrors 1` and `/reload`, then note any Waysigns
   errors.
3. Use the full `/waysigns` commands below. Replace `<peer>` with the other
   player's actual whisper target. For each ping, note the sequence number
   (the third field in `P;1;…`) seen on the receiving side, or `missing`.
   Record the time in the server clock if you can and estimate the delay.
   When a send result is unexpected, copy the result shown in chat.

## Test steps

| Step | Spikes | Actions and observations |
|---|---|---|
| N1 | S8, S9, S13 | Both run `/waysigns probe N1`, `/waysigns spike chan join`, then `/waysigns spike chan status` after a few seconds. Note whether each player is joined to `WaysignsDev1`, any channel notices or ordinary channel chat visible in chat windows, and whether `/waysigns spike chan auto on` reports `on`. Lines prefixed `Channel spike:` are diagnostics. |
| N2 | S3, S8, S9 | Stand near each other in the same zone. Each runs `/waysigns spike chan ping` once and waits for the peer's ping. Note send results, peer delivery, delay, the exact remote sender label and whether the sending player sees their own ping. |
| N3 | S9 | Move far apart within that zone and repeat the two manual pings. Note both locations and delivery in each direction. |
| N4 | S9 | Move to different zones on the same continent and repeat. Note both zones, delivery and delay. |
| N5 | S9 | Move to different continents and repeat. Note both continents, delivery and delay. |
| N6 | S9 | Player B logs out and back in, then runs `/waysigns spike chan join`, `/waysigns spike chan status` and `/waysigns spike chan auto on`. Repeat the two manual pings with both players in a layout that worked earlier, and note whether delivery resumes. |
| N7 | S3, S10, S13 | Form a party. Each runs `/waysigns spike ping party`, then `/waysigns spike ping whisper <peer>`. Note each send and receive result and the exact target format that works, including any suffix or spaces. Leave the party formed for N10. |
| N8 | S10 | If both are in the same guild, each runs `/waysigns spike ping guild`. Note both directions, or record `skipped` if there is no shared guild. |
| N9 | S12 | Use positions where channel pings worked. Player A runs `/waysigns spike burst channel 30`, `/waysigns spike burst whisper 30 <peer>` and `/waysigns spike burst big whisper <peer>`, one at a time. After each, both run `/waysigns spike burst report`. Wait for the sender's batch to finish before starting the next one. Note the batch number, delivery count (target: 30, 30 and one 600-byte record), elapsed time and any errors or disconnects. Swap roles and repeat. If channel pings never worked, record that and still run the whisper tests. |
| N10 | S4, S10, S11 | Keep Player A outdoors and have Player B enter a dungeon. At entry, during a boss encounter if possible, and after the fight, Player A runs `/waysigns spike chan ping` and `/waysigns spike ping party`. At dungeon entry Player B runs `/waysigns probe dungeon`. At each stage Player B runs `/waysigns spike lock test` and notes the printed state, any skipped sends and which pings arrived. Record the group type and any stage you skip. |
| N11 (optional) | S9 | Use different-faction characters. Both join the same named channel from the same zone and repeat the two manual pings. Note whether each could join and receive, or record `skipped`. |
| N12 | S3, S8–S13 | Both run `/waysigns spike chan auto off`, `/waysigns spike chan leave` and `/reload` to save diagnostics. If N11 used other characters, repeat the cleanup on the original test characters. Follow the collection steps below and include any extra accounts used in N11. |

If the sender reports a completed burst and the receiver's count is short, wait
briefly and run `burst report` again before recording the final count. If a batch
does not finish, record where it stopped and any errors.

## Observations

| Step | Player A saw | Player B saw | Notes (time, zone, sequence or batch, send result) |
|---|---|---|---|
| N1 | | | |
| N2 | | | |
| N3 | | | |
| N4 | | | |
| N5 | | | |
| N6 | | | |
| N7 | | | |
| N8 | | | |
| N9 | | | |
| N10 | | | |
| N11 | | | |
| N12 | | | |

## Collecting the logs

Player B sends Player A their `_forever_\WTF\Account\<ACCOUNT>\SavedVariables\Waysigns.lua`
file privately after N12. Player A saves it as
`D:\WowAddonsDev\.cache\waysigns-spike\session2-playerB.lua` and keeps their
own SavedVariables file available for collection. SavedVariables contain player
identifiers. Keep both raw files in the local, ignored cache. Share the observation
table using Player A and Player B.
