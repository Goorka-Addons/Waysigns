local ADDON_NAME, ns = ...

local dev = ns.dev
local channel = dev.channel
local spike = ns:NewModule("CommsSpike", "AceEvent-3.0")
local comm = {}
local PREFIX = ADDON_NAME .. "B"
local RESTRICTION_EVENT = "ADDON_RESTRICTION_STATE_CHANGED"
local MAX_MESSAGES = 50
local lastLockdown
local commReady
local cancelQueued

local function call(name, ...)
	local api = dev.resolve(name)
	if type(api) == "function" then
		local ok, first, second = dev.safe(api, ...)
		if ok then
			return first, second
		end
	end
end

local function timeStamp()
	return call("GetServerTime")
end

local function lockEntry(event, state)
	local inInstance, instanceType = call("IsInInstance")
	return {
		event = event, state = state, time = timeStamp(),
		inInstance = inInstance, instanceType = instanceType,
		map = call("C_Map.GetBestMapForUnit", "player"),
	}
end

local function observeLockdown(event, ...)
	local state = channel.lockdown()
	if event ~= RESTRICTION_EVENT and state == lastLockdown then
		return
	end
	local entry = lockEntry(event, state)
	if event == RESTRICTION_EVENT then
		local args = { n = select("#", ...), ... }
		local isSecret = dev.resolve("issecretvalue")
		if type(isSecret) == "function" then
			for i = 1, args.n do
				if isSecret(args[i]) then
					args[i] = "<secret>"
				end
			end
		end
		entry.args = args
	end
	dev.push("lock", entry, 200)
	lastLockdown = state
end

local function testLockdown(input)
	if input:lower() ~= "test" then
		ns:Print("Usage: /waysigns spike lock test")
		return
	end
	local entry = lockEntry("test", channel.lockdown())
	local index = channel.index()
	if call("IsInGroup") then
		entry.party = channel.sendPing("PARTY")
	end
	if index then
		entry.channel = channel.sendPing("CHANNEL", index)
	end
	dev.push("lock", entry, 200)
	local function label(attempt, unavailable)
		if not attempt then
			return unavailable
		end
		if attempt.skipped then
			return attempt.skipped
		end
		local result = attempt.result
		if result.ok or result[1] == "unavailable" then
			return tostring(result[1])
		end
		return "error"
	end
	ns:Print(("Lockdown=%s; party=%s; channel=%s."):format(
		tostring(entry.state), label(entry.party, "not grouped"), label(entry.channel, "not joined")))
end

local function burstData()
	local db = dev.db()
	db.burst = db.burst or { sent = {}, recv = {} }
	return db.burst
end

local function append(entries, entry, cap)
	entries[#entries + 1] = entry
	while #entries > cap do
		table.remove(entries, 1)
	end
end

local function receive(_, text, distribution, sender)
	local batchText, sequenceText = text:match("^S;1;(%d%d%d%d%d%d)(%d%d);")
	local sequence = tonumber(sequenceText)
	if not sequence or sequence < 1 or sequence > MAX_MESSAGES then
		return
	end
	local entries = burstData().recv
	local batch = tonumber(batchText)
	local now = timeStamp()
	local uptime = call("GetTime")
	local entry
	for i = #entries, 1, -1 do
		local candidate = entries[i]
		if candidate.sender == sender and candidate.dist == distribution and candidate.batch == batch then
			entry = candidate
			break
		end
	end
	if not entry then
		entry = {
			sender = sender, dist = distribution, batch = batch, sequences = {},
			count = 0, bytes = 0, first = now, firstUptime = uptime, duplicates = 0,
		}
		append(entries, entry, 50)
	end
	if entry.sequences[sequence] then
		entry.duplicates = entry.duplicates + 1
		return
	end
	entry.sequences[sequence] = true
	entry.count, entry.bytes = entry.count + 1, entry.bytes + #text
	entry.last, entry.lastUptime = now, uptime
end

function spike:OnEnable()
	lastLockdown = nil
	observeLockdown("enable")
	for _, event in ipairs({
		RESTRICTION_EVENT, "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
		"ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	}) do
		if call("C_EventUtils.IsEventValid", event) ~= false then
			dev.safe(self.RegisterEvent, self, event, observeLockdown)
		end
	end
	local aceComm = LibStub("AceComm-3.0", true)
	if aceComm and dev.safe(aceComm.Embed, aceComm, comm) then
		commReady = dev.safe(comm.RegisterComm, comm, PREFIX, receive)
	end
	burstData().receiverRegistered = commReady == true
end

function spike:OnDisable()
	if commReady then
		dev.safe(comm.UnregisterComm, comm, PREFIX)
		commReady = nil
	end
	if cancelQueued then
		cancelQueued()
		cancelQueued = nil
	end
end

local function report()
	local db = burstData()
	local sent = db.sent[#db.sent]
	ns:Print(("Burst spike: %d send batches, %d receive batches."):format(#db.sent, #db.recv))
	if sent then
		local elapsed = sent.finishedUptime and sent.startedUptime and (sent.finishedUptime - sent.startedUptime)
		local duration = elapsed and (" in %.2fs"):format(elapsed) or ""
		ns:Print(("Burst #%d %s: %d/%d sent, %d complete%s"):format(
			sent.batch, sent.dist, sent.successful, sent.count, sent.completed, duration))
	end
	for i = math.max(1, #db.recv - 4), #db.recv do
		local received = db.recv[i]
		ns:Print(("Burst #%d %s from %s: %d records, %d bytes."):format(
			received.batch, received.dist, received.sender, received.count, received.bytes))
	end
end

local function resultCode(name, fallback)
	return dev.resolve("Enum.SendAddonMessageResult." .. name) or fallback
end

local function makePayload(batch, sequence, map, timestamp, big)
	local text = ("S;1;%06d%02d;Player-ThroughputTest;%d;512;388;1;2;14;0;0;0;%d"):format(
		batch, sequence, map, timestamp)
	if big then
		return text .. ";" .. string.rep("x", 599 - #text)
	end
	return text
end

local function sendProgress(context, sentBytes, totalBytes, result)
	local record, batch = context.record, context.batch
	local now, uptime = timeStamp(), call("GetTime")
	record.chunks[#record.chunks + 1] = { bytes = sentBytes, time = now, uptime = uptime, result = result }
	-- The bundled AceComm forwards ChatThrottleLib's boolean success flag.
	if result ~= true and result ~= context.successCode then
		record.failed = true
	end
	if sentBytes == totalBytes then
		record.finished = now
		batch.completed = batch.completed + 1
		if not record.failed then
			record.sent = now
			batch.successful = batch.successful + 1
		end
		if batch.completed == batch.count then
			batch.finished, batch.finishedUptime = now, uptime
		end
	end
end

local function startBurst(dist, count, target, big)
	local lockdown = channel.lockdown()
	if lockdown == true or lockdown == "error" then
		ns:Print("Burst spike: messaging is restricted or the lockdown check failed.")
		return
	end
	local _, aceCommMinor = LibStub("AceComm-3.0", true)
	local queues = dev.resolve("ChatThrottleLib.Prio.BULK.ByName")
	if not commReady or aceCommMinor ~= 14 or dev.resolve("ChatThrottleLib.version") ~= 32 or type(queues) ~= "table" then
		ns:Print("Burst spike: the AceComm/ChatThrottleLib queue layout has not been verified for this version.")
		return
	end
	local rawSend = dev.resolve("C_ChatInfo.SendAddonMessage")
	if type(rawSend) ~= "function" then
		ns:Print("Burst spike: SendAddonMessage is unavailable.")
		return
	end
	if queues[PREFIX] then
		ns:Print("Burst spike: wait for the previous burst to drain.")
		return
	end

	local burst = burstData()
	local batchID = (burst.sequence or 0) % 999999 + 1
	burst.sequence = batchID
	local batch = {
		batch = batchID, dist = dist, target = target, count = count, big = big,
		started = timeStamp(), startedUptime = call("GetTime"),
		completed = 0, successful = 0, records = {},
	}
	append(burst.sent, batch, 20)
	local map = call("C_Map.GetBestMapForUnit", "player") or 0
	local successCode = resultCode("Success", 0)
	local throttleCode = resultCode("AddonMessageThrottle", 3)
	local errorCode = resultCode("GeneralError", 9)
	local cancelled = false
	local channelState = dev.db().chan
	local channelLeave = channelState and channelState.leave
	cancelQueued = function() cancelled = true end
	local function sendQueued(...)
		if cancelled then
			return errorCode
		end
		local state = channel.lockdown()
		if state == true then
			-- ChatThrottleLib keeps throttled packets queued and retries them.
			return throttleCode
		end
		if state == "error" or (dist == "CHANNEL" and (channel.index() ~= target or channelState.leave ~= channelLeave)) then
			return errorCode
		end
		return rawSend(...)
	end

	for i = 1, count do
		local state = channel.lockdown()
		if state == true or state == "error" then
			batch.interrupted = "lockdown"
			break
		end
		local text = makePayload(batchID, i, map, batch.started or 0, big)
		local record = { sequence = i, bytes = #text, chunks = {} }
		batch.records[i] = record
		local context = { record = record, batch = batch, successCode = successCode }
		local firstNew = queues[PREFIX] and (#queues[PREFIX] + 1) or 1
		local ok = dev.safe(comm.SendCommMessage, comm, PREFIX, text, dist, target, "BULK", sendProgress, context)
		-- AceComm may queue chunks for a later frame. Guard only this spike's
		-- new packets without changing the library or the game's send function.
		local pipe = queues[PREFIX]
		if pipe then
			for j = firstNew, #pipe do
				pipe[j].f = sendQueued
			end
		end
		if not ok then
			batch.interrupted = "send error"
			break
		end
	end
	ns:Print(("Burst #%d %s: submitted %d/%d record(s)%s."):format(
		batchID, dist, #batch.records, count, batch.interrupted and (" (" .. batch.interrupted .. ")") or ""))
end

local function burstCommand(input)
	local command, rest = input:match("^(%S*)%s*(.-)$")
	local big = command:lower() == "big"
	local dist, count, target
	if command:lower() == "report" and rest == "" then
		report()
		return
	elseif big then
		dist, target = rest:match("^(%S*)%s*(.-)$")
		count = 1
	else
		dist = command
		local amount
		amount, target = rest:match("^(%d+)%s*(.-)$")
		count = math.min(MAX_MESSAGES, tonumber(amount) or 0)
	end
	dist = dist:upper()
	if count > 0 then
		if dist == "CHANNEL" and target == "" then
			local index = channel.index()
			if index then
				startBurst(dist, count, index, big)
			else
				ns:Print("Burst spike: join the test channel first.")
			end
			return
		elseif dist == "WHISPER" and target and target ~= "" then
			startBurst(dist, count, target, big)
			return
		elseif (dist == "PARTY" or dist == "GUILD") and target == "" then
			startBurst(dist, count, nil, big)
			return
		end
	end
	ns:Print("Usage: /waysigns spike burst channel|party|guild <n>, whisper <n> <target>, big <dist> [target], or report")
end

dev.spikes.lock = testLockdown
dev.spikes.burst = burstCommand
