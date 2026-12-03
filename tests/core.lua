local ADDON_NAME, ns = ...

ns.test(ADDON_NAME .. " initializes AceDB and prints slash help", function()
	local client = ns.newWorld():connect("Aster-Forever")
	ns.equal(client.addon.db.profile.enabled, true, "Default profile")
	ns.equal(client.addon.db:GetCurrentProfile(), "Default", "Profile key")
	client:command("")
	assert(client.chat[#client.chat]:find("/waysigns help", 1, true), "Expected slash help")
end)

ns.test("Core routes a command with its arguments", function()
	local client = ns.newWorld():connect("Aster-Forever")
	local received
	client.addon.commands.sample = function(value) received = value end
	client:command("  SaMpLe  two words  ")
	ns.equal(received, "two words", "Command arguments")
end)
