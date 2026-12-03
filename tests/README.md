# Automated tests

Run from the Waysigns repository root with Lua 5.1 and the Ace3 libraries
available under `Libs/`.

```sh
lua5.1 tests/run.lua
```

On Windows, use the path or name of your Lua 5.1 executable. The regular addon
library setup is `..\scripts\fetch-libs.ps1 -Name Waysigns`. For a separate copy
of Ace3, set `WAYSIGNS_TEST_LIBS` to its root directory. CI uses Ace3
`Release-r1403`.

The runner reports each case and exits with status 1 if any case fails.
GitHub Actions runs it on pushes and pull requests alongside Luacheck.

The core suite loads `Core.lua` with real Ace3 libraries in a simulated WoW
client. It checks SavedVariables defaults, migration and reload, protection of
future schemas, and slash command routing.

Add new cases to a registered suite or register a new test file in `run.lua`.
Use a fresh world for each scenario. The M0 network suite and spike code are
available in the [M0 results and history](../docs/spikes/M0-results.md#spike-code-reference).
Use the [live checklist](../docs/spikes/network-test.md) to gather Forever
observations with the M0 test build.
