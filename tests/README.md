# Automated tests

Run from the Waysigns repository root with Lua 5.1 and the Ace3 libraries
available under `Libs/`.

```sh
lua5.1 tests/run.lua
```

On Windows, use the path or name of your Lua 5.1 executable. The regular addon
library setup is `..\scripts\fetch-libs.ps1 -Name Waysigns`. For a separate copy
of Ace3, set `WAYSIGNS_TEST_LIBS` to its root directory. CI uses Ace3
`Release-r1403`, which bundles AceComm minor 14 and ChatThrottleLib 32.

The runner reports each case and exits with status 1 if any case fails.
GitHub Actions runs it on pushes and pull requests alongside Luacheck.

The core suite loads `Core.lua` with real Ace3 libraries and checks database
initialization and slash command routing. The network suite loads the spike
modules in isolated clients. The fixture supplies the WoW APIs, events, clock
and transport. The tests drive the slash commands and inspect both clients'
diagnostics while using the real AceComm reassembly and ChatThrottleLib queues.

Add new cases to a registered suite or register a new test file in `run.lua`.
Use a fresh world for each scenario. Put real client observations in
[M0-results.md](../docs/spikes/M0-results.md) after following the
[live checklist](../docs/spikes/network-test.md).
