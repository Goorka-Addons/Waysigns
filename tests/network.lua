local ADDON_NAME, ns = ...

local aName, bName = "Aster-Forever", "Briar-Forever"
local channelName = "WaysignsDev1"
local files = { "Dev/Dev.lua", "Dev/MapSpike.lua", "Dev/ChannelSpike.lua", "Dev/CommsSpike.lua" }
local equal = ns.equal

local function clients(optionsA, optionsB)
	local world = ns.newWorld()
	return world, world:connect(aName, optionsA, files), world:connect(bName, optionsB, files)
end

local function data(client)
	return client.addon.db.global.dev
end

local function last(entries)
	return entries and entries[#entries]
end

local function join(world, a, b)
	a:command("spike chan join")
	b:command("spike chan join")
	world:advance(2.1)
	equal(a.channel, channelName, "Player A channel")
	equal(b.channel, channelName, "Player B channel")
end

local function checkPing(sender, receiver, distribution)
	local sent, received = last(data(sender).chan.sent), last(data(receiver).chan.recv)
	equal(sent.result[1], sender.world.results.Success, "Send result")
	equal(received.dist, distribution, "Received distribution")
	equal(received.sender, sender.name, "Received sender label")
	equal(received.text, sent.text, "Received ping payload")
	equal(tonumber(received.text:match("^P;1;(%d+);")), sent.seq, "Received sequence")
end

ns.test("Channel joins asynchronously and hides from both clients' chat windows", function()
	local world, a, b = clients({ index = 2 }, { index = 7 })
	a:command("spike chan join")
	a:command("spike chan join")
	equal(a.channel, nil, "Pending join")
	equal(#a.timers, 2, "One join and one chat hide timer")
	assert(a.chat[#a.chat]:find("waiting for the join result", 1, true))
	b:command("spike chan join")
	world:advance(2.1)
	for _, client in ipairs({ a, b }) do
		local diag = data(client).chan
		equal(client.channel, channelName, "Active channel")
		equal(client.env.ChatFrame1.channels[channelName], nil, "Hidden channel")
		equal(diag.hide.index, client.channelIndex, "Local channel index")
		equal(diag.hide.api, "ChatFrame_RemoveChannel", "Chat hide API")
		equal(diag.hide.reason, "timer", "Delayed chat hide confirmation")
		equal(last(diag.notices).args[9], channelName, "Channel notice base name")
	end
	a:command("spike chan ping")
	checkPing(a, b, "CHANNEL")
	equal(last(data(a).chan.sent).target, 2, "Sender's channel index")
	equal(last(data(b).chan.recv).localID, 7, "Receiver's channel index")
	equal(last(data(b).chan.recv).channelName, channelName, "Channel event name")
	checkPing(a, a, "CHANNEL")
	b:command("spike chan ping")
	checkPing(b, a, "CHANNEL")
end)

ns.test("Channel respects simulated reach and records successful sends without delivery", function()
	local world, a, b = clients({ map = 1456 }, { map = 1411 })
	local otherFaction = world:connect("Cedar-Forever", { faction = "Horde" }, files)
	otherFaction:command("spike chan join")
	join(world, a, b)
	a:command("spike chan ping")
	checkPing(a, b, "CHANNEL")
	equal(last(data(b).chan.recv).myMap, b.map, "Receiver map")
	equal(data(otherFaction).chan.recv, nil, "Different faction receive history")
	world.channelReach = function(sender, peer) return sender.map == peer.map end
	a:command("spike chan ping")
	equal(last(data(a).chan.sent).result[1], world.results.Success, "API success")
	equal(#data(b).chan.recv, 1, "No delivery outside simulated scope")
end)

ns.test("Automatic pings stop on leave and require manual restart after relog", function()
	local world, a, b = clients()
	join(world, a, b)
	b:command("spike chan auto on")
	b:command("spike chan auto on")
	world:advance(29)
	equal(#world.traffic, 0, "No early automatic pings")
	world:advance(1.1)
	equal(#world.traffic, 1, "One automatic ping per interval")
	checkPing(b, a, "CHANNEL")
	local saved = b:disconnect()
	b = world:connect(bName, { saved = saved, index = 4 }, files)
	world:advance(31)
	equal(#world.traffic, 1, "No automatic sends after relog")
	equal(b.channel, nil, "Fresh channel membership")
	equal(last(data(b).chan.sent).seq, 1, "Saved sequence after relog")
	b:command("spike chan join")
	world:advance(2.1)
	b:command("spike chan ping")
	checkPing(b, a, "CHANNEL")
	equal(last(data(b).chan.sent).seq, 2, "Continued sequence")
	b:command("spike chan auto on")
	b:command("spike chan auto off")
	world:advance(31)
	equal(#world.traffic, 2, "No sends after auto off")
	b:command("spike chan auto on")
	b:command("spike chan leave")
	world:advance(31)
	equal(#world.traffic, 2, "No sends after leaving")
	equal(b.channel, nil, "Left channel")
end)

ns.test("Channel commands respect combat and module shutdown", function()
	local world, a, b = clients()
	a.combat = true
	a:command("spike chan join")
	world:advance(3)
	equal(a.channel, nil, "No join during combat")
	a.combat = false
	join(world, a, b)
	a.combat = true
	a:command("spike chan leave")
	equal(a.channel, channelName, "No leave during combat")
	a.combat = false
	a:command("spike chan auto on")
	a.addon:DisableModule("ChannelSpike")
	b:command("spike chan ping")
	world:advance(31)
	equal(#world.traffic, 1, "Only peer traffic after disable")
	equal(data(a).chan.recv, nil, "Receive handler unregistered")
end)

ns.test("Party, raid, guild and whisper pings reach the expected recipient in both directions", function()
	local groups = { party = "party", raid = "raid", guild = "guild" }
	local world, a, b = clients(groups, groups)
	local observer = world:connect("Cedar-Forever", {}, files)
	for _, distribution in ipairs({ "PARTY", "RAID", "GUILD", "WHISPER" }) do
		local argument = distribution:lower()
		a:command("spike ping " .. argument .. (distribution == "WHISPER" and " " .. bName or ""))
		checkPing(a, b, distribution)
		b:command("spike ping " .. argument .. (distribution == "WHISPER" and " " .. aName or ""))
		checkPing(b, a, distribution)
	end
	equal(last(data(a).chan.sent).target, bName, "Exact whisper target")
	equal(data(observer).chan.recv, nil, "Unrelated client receive history")
end)

ns.test("Invalid commands and non-success or missing WoW send APIs are observable", function()
	local world, a, b = clients({}, { invalidEvent = "ADDON_RESTRICTION_STATE_CHANGED" })
	a:command("spike ping whisper")
	a:command("spike ping party extra")
	a:command("spike chan ping")
	equal(#world.traffic, 0, "Invalid command send count")
	a:command("spike ping party")
	equal(last(data(a).chan.sent).result[1], world.results.NotInGroup, "Missing group result")
	a:command("spike ping whisper Outside-Forever")
	equal(last(data(a).chan.sent).result[1], world.results.GeneralError, "Unknown whisper target result")
	equal(data(b).chan.recv, nil, "No receptions for failed sends")
	a.env.C_ChatInfo.SendAddonMessage = nil
	a:command("spike ping whisper " .. bName)
	equal(last(data(a).chan.sent).result[1], "unavailable", "Missing send function")
	equal(#world.traffic, 2, "No raw send with missing function")
	local lockCount = #data(b).lock
	b:setLockdown(true)
	equal(#data(b).lock, lockCount, "Unavailable restriction event is skipped")
	b:fire("ENCOUNTER_START")
	equal(last(data(b).lock).state, true, "Encounter fallback samples lockdown")
end)

ns.test("Lockdown blocks direct, automatic and test sends and captures dungeon context", function()
	local world, a, b = clients({ party = "group" }, { party = "group" })
	join(world, a, b)
	a.instance = "party"
	a:command("spike chan auto on")
	a:setLockdown(true)
	a:command("spike ping whisper " .. bName)
	a:command("spike lock test")
	local lock = last(data(a).lock)
	equal(lock.state, true, "Logged lockdown state")
	equal(lock.inInstance, true, "Instance flag")
	equal(lock.instanceType, "party", "Instance type")
	equal(lock.party.skipped, "lockdown", "Party in lockdown")
	equal(lock.channel.skipped, "lockdown", "Channel in lockdown")
	world:advance(30.1)
	equal(last(data(a).chan.sent).skipped, "lockdown", "Automatic ping in lockdown")
	equal(#world.traffic, 0, "No send API calls during lockdown")
	a:setLockdown(false)
	equal(last(data(a).lock).event, "ADDON_RESTRICTION_STATE_CHANGED", "Released restriction event")
	a:command("spike ping party")
	checkPing(a, b, "PARTY")
	a.env.C_ChatInfo.InChatMessagingLockdown = function() return "unknown" end
	a:command("spike ping party")
	equal(last(data(a).chan.sent).skipped, "lockdown check failed", "Malformed lockdown response")
	equal(#world.traffic, 1, "Send calls after malformed response")
end)

local function checkBurst(sender, receiver, count)
	local sent = last(data(sender).burst.sent)
	local received = last(data(receiver).burst.recv)
	equal(sent.completed, count, "Completed sends")
	equal(sent.successful, count, "Successful sends")
	equal(received.batch, sent.batch, "Received batch ID")
	equal(received.sender, sender.name, "Burst sender")
	equal(received.dist, sent.dist, "Burst distribution")
	equal(received.count, count, "Received record count")
	local bytes = 0
	for sequence = 1, count do
		equal(received.sequences[sequence], true, "Received sequence " .. sequence)
		bytes = bytes + sent.records[sequence].bytes
	end
	equal(received.bytes, bytes, "Received payload bytes")
	assert(sent.finishedUptime >= sent.startedUptime and received.lastUptime >= received.firstUptime)
end

ns.test("AceComm delivers 30-record channel and whisper bursts in both directions", function()
	local world, a, b = clients()
	join(world, a, b)
	for _, sender in ipairs({ a, b }) do
		local receiver = sender == a and b or a
		for _, arguments in ipairs({ "channel 30", "whisper 30 " .. receiver.name }) do
			sender:command("spike burst " .. arguments)
			world:advance(20)
			checkBurst(sender, receiver, 30)
			receiver:command("spike burst report")
			assert(receiver.chat[#receiver.chat]:find("30 records", 1, true), "Expected received count in report")
		end
	end
end)

ns.test("AceComm delivers one 600-byte record after receiving three chunks", function()
	local world, a, b = clients()
	a:command("spike burst big whisper " .. bName)
	equal(data(b).burst.recv[1], nil, "No record before chunks arrive")
	world:advance(20)
	checkBurst(a, b, 1)
	equal(last(data(b).burst.recv).bytes, 600, "Reassembled payload size")
	equal(#world.traffic, 3, "Raw chunk count")
	for i, size in ipairs({ 255, 255, 93 }) do
		equal(world.traffic[i].prefix, ADDON_NAME .. "B", "Burst prefix")
		equal(#world.traffic[i].text, size, "Raw chunk size " .. i)
		equal(world.traffic[i].text:byte(1), i, "Multipart header " .. i)
	end
end)

ns.test("Queued AceComm packets pause for lockdown and resume without loss", function()
	local world, a, b = clients()
	a:command("spike burst whisper 30 " .. bName)
	equal(#world.traffic, 0, "Burst queued at login")
	a:setLockdown(true)
	a:command("spike burst whisper 1 " .. bName)
	equal(#data(a).burst.sent, 1, "New batch rejected during lockdown")
	world:advance(5)
	equal(world.lockdownSends, 0, "No game API calls from the queue during lockdown")
	equal(last(data(a).burst.sent).completed, 0, "No queue completion during lockdown")
	a:setLockdown(false)
	world:advance(20)
	checkBurst(a, b, 30)
end)

ns.test("Burst commands cap batch size and wait for an earlier batch to drain", function()
	local world, a, b = clients()
	a:command("spike burst whisper 999 " .. bName)
	a:command("spike burst whisper 1 " .. bName)
	equal(#data(a).burst.sent, 1, "Second batch cannot start while queued")
	world:advance(20)
	checkBurst(a, b, 50)
	a:command("spike burst whisper 1 " .. bName)
	world:advance(5)
	equal(#data(a).burst.sent, 2, "Next batch after drain")
	checkBurst(a, b, 1)
end)

ns.test("Leaving the channel invalidates an old queued burst even after rejoining", function()
	local world, a, b = clients()
	a:command("spike chan join")
	b:command("spike chan join")
	world:advance(0.3)
	a:command("spike burst channel 30")
	local sent = last(data(a).burst.sent)
	assert(sent.completed < 30, "Expected queued packets")
	local attempted = #world.traffic
	a:setLockdown(true)
	a:command("spike chan leave")
	a:command("spike chan join")
	world:advance(2.1)
	equal(a.channel, channelName, "Rejoined channel")
	a:setLockdown(false)
	world:advance(20)
	equal(#world.traffic, attempted, "Old packets never call the send API")
	equal(sent.completed, 30, "Queue finishes")
	equal(sent.successful, attempted, "Only packets sent before leaving succeed")
	local received = last(data(b).burst.recv)
	equal(received and received.count or 0, attempted, "Peer only receives the original sends")
end)

ns.test("Throttle errors retry and duplicate burst records count once", function()
	local world, a, b = clients()
	a.nextResult = world.results.AddonMessageThrottle
	a:command("spike burst whisper 1 " .. bName)
	world:advance(10)
	checkBurst(a, b, 1)
	equal(#world.traffic, 2, "API attempted send twice")
	local packet = last(world.traffic)
	b:fire("CHAT_MSG_ADDON", packet.prefix, packet.text, packet.dist, packet.sender, packet.target)
	checkBurst(a, b, 1)
	equal(last(data(b).burst.recv).duplicates, 1, "Duplicate count")
end)

ns.test("Ping and restriction histories are bounded and retain newest observations", function()
	local world, a, b = clients()
	join(world, a, b)
	for _ = 1, 51 do a:command("spike chan ping 100") end
	equal(#world.traffic, 510, "Manual command clamped to ten pings")
	equal(#data(a).chan.sent, 200, "Send history bound")
	equal(data(a).chan.sent[1].seq, 311, "First retained send sequence")
	equal(#data(b).chan.recv, 500, "Receive history bound")
	checkPing(a, b, "CHANNEL")
	for i = 1, 205 do a:setLockdown(i % 2 == 0) end
	equal(#data(a).lock, 200, "Restriction history bound")
	equal(last(data(a).lock).state, false, "Last restriction observation")
end)
