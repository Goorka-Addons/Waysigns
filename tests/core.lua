local ADDON_NAME, ns = ...

ns.test(ADDON_NAME .. " initializes AceDB and prints slash help", function()
	local client = ns.newWorld():connect("Aster-Forever")
	local db = client.addon.db
	ns.equal(db:GetCurrentProfile(), "Default", "Profile key")
	ns.equal(db.global.version, 1, "Schema version")
	for _, key in ipairs({ "signs", "tombs", "blocked", "hidden" }) do
		ns.equal(next(db.global[key]), nil, "Empty global table " .. key)
	end
	ns.equal(next(db.char.mine), nil, "Empty own signs")
	ns.equal(next(db.char.voted), nil, "Empty votes")
	ns.equal(db.char.lastPlaced, 0, "Initial placement time")
	ns.equal(db.profile.enabled, true, "Addon enabled")
	ns.equal(db.profile.channels.party, true, "Party enabled")
	ns.equal(db.profile.channels.guild, true, "Guild enabled")
	ns.equal(db.profile.channels.public, nil, "Public channel")
	ns.equal(db.profile.minimap, true, "Minimap enabled")
	ns.equal(db.profile.radius, 25, "Proximity radius")
	ns.equal(db.profile.minScore, -2, "Minimum score")
	ns.equal(db.profile.showAuthor, true, "Show author")
	ns.equal(db.profile.sound, false, "Sound disabled")
	client:command("")
	assert(client.chat[#client.chat]:find("/waysigns help", 1, true), "Expected slash help")
end)

ns.test("Core migrates an M0 save and preserves custom profile and character data", function()
	local name = "Aster-Forever"
	local charKey = "Aster - Forever"
	local saved = {
		global = { dev = { probe = true }, custom = { keep = true } },
		char = { [charKey] = { lastPlaced = 100 } },
		profileKeys = { [charKey] = "Travel" },
		profiles = {
			Travel = { enabled = false, channels = { party = false }, minimap = false },
			Default = { radius = 30 },
		},
	}
	local world = ns.newWorld()
	local client = world:connect(name, { saved = saved })
	local db = client.addon.db
	ns.equal(db.global.version, 1, "Migrated schema version")
	ns.equal(db.global.dev, nil, "Cleared M0 diagnostics")
	ns.equal(db.global.custom.keep, true, "Unrelated global data")
	ns.equal(db.char.lastPlaced, 100, "Saved placement time")
	ns.equal(db:GetCurrentProfile(), "Travel", "Selected custom profile")
	ns.equal(db.profile.enabled, false, "Saved addon opt-out")
	ns.equal(db.profile.channels.party, false, "Saved party opt-out")
	ns.equal(db.profile.channels.guild, true, "Missing guild preference initialized")
	ns.equal(db.profile.minimap, false, "Saved minimap opt-out")
	ns.equal(db.profiles.Default.radius, 30, "Inactive profile preserved")

	saved = client:disconnect()
	ns.equal(saved.global.version, 1, "Persisted schema marker after logout")
	ns.equal(saved.global.dev, nil, "No diagnostics in the saved file")
	db = world:connect(name, { saved = saved }).addon.db
	ns.equal(db.global.version, 1, "Reloaded migrated schema")
	ns.equal(db.global.custom.keep, true, "Reloaded global data")
	ns.equal(db.char.lastPlaced, 100, "Reloaded placement time")
	ns.equal(db:GetCurrentProfile(), "Travel", "Reloaded profile key")
	ns.equal(db.profile.channels.party, false, "Reloaded party opt-out")
end)

ns.test("Core leaves future schemas unopened and keeps slash help available", function()
	local global = { version = 2, dev = { keep = true } }
	local profile = { radius = 9 }
	local saved = { global = global, profiles = { Default = profile } }
	local client = ns.newWorld():connect("Aster-Forever", { saved = saved })
	ns.equal(client.addon.db, nil, "Future database unopened")
	ns.equal(client.addon:IsEnabled(), false, "Startup disabled for a future schema")
	client:command("")
	assert(client.chat[#client.chat]:find("/waysigns help", 1, true), "Expected slash help")

	local persisted = client:disconnect()
	ns.equal(persisted, saved, "Original SavedVariables table")
	ns.equal(persisted.global, global, "Original global section")
	ns.equal(global.version, 2, "Preserved newer marker")
	ns.equal(global.dev.keep, true, "No legacy cleanup on future schema")
	ns.equal(global.signs, nil, "No older defaults installed")
	ns.equal(persisted.profiles.Default, profile, "Original profile")
	ns.equal(persisted.profileKeys, nil, "No AceDB profile metadata added")
end)

ns.test("Core routes a command with its arguments", function()
	local client = ns.newWorld():connect("Aster-Forever")
	local received
	client.addon.commands.sample = function(value) received = value end
	client:command("  SaMpLe  two words  ")
	ns.equal(received, "two words", "Command arguments")
end)
