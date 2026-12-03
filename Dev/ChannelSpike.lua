local ADDON_NAME, ns = ...

local dev = ns.dev
local spike = ns:NewModule("ChannelSpike", "AceEvent-3.0")
local channel = {}
dev.channel = channel

local PREFIX = ADDON_NAME
local DEFAULT_NAME = "WaysignsDev1"
local autoTicker
local pendingHide

local function data()
	local db = dev.db()
	db.chan = db.chan or {}
	return db.chan
end

local function invoke(name, ...)
	local fn = dev.resolve(name)
	if type(fn) ~= "function" then
		return false, "unavailable"
	end
	return dev.safe(fn, ...)
end

local function value(name, ...)
	local ok, result = invoke(name, ...)
	if ok then
		return result
	end
end

local function capture(ok, ...)
	return { ok = ok, n = select("#", ...), ... }
end

local function append(key, entry, cap)
	local db = data()
	local entries = db[key] or {}
	db[key] = entries
	entries[#entries + 1] = entry
	while #entries > cap do
		table.remove(entries, 1)
	end
end

local function channelName()
	return data().name or DEFAULT_NAME
end

function channel.index()
	local index = value("GetChannelName", channelName())
	if type(index) == "number" and index > 0 then
		return index
	end
end

function channel.lockdown()
	local ok, restricted = invoke("C_ChatInfo.InChatMessagingLockdown")
	if ok and type(restricted) == "boolean" then
		return restricted
	end
	if not ok and restricted == "unavailable" then
		return "unavailable"
	end
	return "error"
end

local function currentMap()
	return value("C_Map.GetBestMapForUnit", "player")
end

local function resultLabel(result)
	if not result.ok and result[1] == "unavailable" then
		return "unavailable"
	end
	if not result.ok then
		return "error"
	end
	return tostring(result[1])
end

function channel.sendPing(dist, target)
	local db = data()
	local seq = (db.seq or 0) + 1
	db.seq = seq
	local timestamp = value("GetServerTime")
	local map = currentMap()
	local text = ("P;1;%d;%d;%d"):format(seq, timestamp or 0, map or 0)
	local lockdown = channel.lockdown()
	local entry = {
		seq = seq, sent = timestamp, myMap = map, dist = dist, target = target,
		text = text, lockdown = lockdown,
	}
	if lockdown == true or lockdown == "error" then
		entry.skipped = lockdown == true and "lockdown" or "lockdown check failed"
	else
		entry.result = capture(invoke("C_ChatInfo.SendAddonMessage", PREFIX, text, dist, target))
	end
	append("sent", entry, 200)
	return entry
end

local function sendLabel(entry)
	return entry and (entry.skipped or resultLabel(entry.result)) or "-"
end

local function inCombat()
	return value("InCombatLockdown")
end

local function hideChannel(reason)
	local name = channelName()
	local index = channel.index()
	local snapshot = { reason = reason, name = name, index = index, windows = {}, removals = {} }
	data().hide = snapshot
	if index and not inCombat() then
		local numWindows = dev.resolve("NUM_CHAT_WINDOWS") or dev.resolve("Constants.ChatFrameConstants.MaxChatWindows") or 0
		local remove = dev.resolve("ChatFrameUtil.RemoveChannel")
		if type(remove) == "function" then
			snapshot.api = "ChatFrameUtil.RemoveChannel"
		else
			remove = dev.resolve("ChatFrame_RemoveChannel")
			if type(remove) == "function" then
				snapshot.api = "ChatFrame_RemoveChannel"
			else
				snapshot.api = "ChatFrame:RemoveChannel"
			end
		end
		for i = 1, numWindows do
			local frame = dev.resolve("ChatFrame" .. i)
			if frame then
				local removeFromFrame = type(remove) == "function" and remove or frame.RemoveChannel
				if type(removeFromFrame) == "function" then
					snapshot.removals[i] = capture(dev.safe(removeFromFrame, frame, name))
				end
				snapshot.windows[i] = capture(invoke("GetChatWindowChannels", i))
			end
		end
	elseif index then
		snapshot.skipped = "combat"
	end
	snapshot.channels = capture(invoke("GetChannelList"))
end

local function joinChannel()
	if inCombat() then
		ns:Print("Channel spike: try joining again after combat.")
		return
	end
	if pendingHide then
		ns:Print("Channel spike: waiting for the join result.")
		return
	end
	if channel.index() then
		hideChannel("already joined")
		ns:Print("Channel spike: already joined " .. channelName())
		return
	end

	local name = channelName()
	local request = {}
	pendingHide = request
	local result = capture(invoke("JoinTemporaryChannel", name))
	data().join = { name = name, result = result }
	if result.ok then
		local scheduled = invoke("C_Timer.After", 2, function()
			if pendingHide == request then
				pendingHide = nil
				hideChannel("timer")
			end
		end)
		if not scheduled and pendingHide == request then
			pendingHide = nil
			hideChannel("immediate")
		end
	else
		pendingHide = nil
	end
	ns:Print(("Channel spike: join %s (%s)."):format(name, resultLabel(result)))
end

local function stopAuto()
	local ticker = autoTicker
	autoTicker = nil
	if ticker then
		dev.safe(ticker.Cancel, ticker)
	end
end

local function leaveChannel()
	if inCombat() then
		ns:Print("Channel spike: try leaving again after combat.")
		return
	end
	stopAuto()
	pendingHide = nil
	local result = capture(invoke("LeaveChannelByName", channelName()))
	data().leave = { name = channelName(), result = result }
	ns:Print(("Channel spike: leave %s (%s)."):format(channelName(), resultLabel(result)))
end

local function sendChannelPings(count)
	local index = channel.index()
	if not index then
		ns:Print("Channel spike: join the test channel first.")
		return
	end
	local last
	for _ = 1, count do
		last = channel.sendPing("CHANNEL", index)
		if last.skipped then
			break
		end
	end
	ns:Print("Channel spike: last ping result " .. sendLabel(last))
end

local function autoPing(mode)
	if mode == "off" then
		stopAuto()
	elseif mode == "on" and channel.index() then
		if not autoTicker then
			local ticker
			ticker = value("C_Timer.NewTicker", 30, function()
				if autoTicker == ticker and ticker then
					if channel.index() then
						sendChannelPings(1)
					else
						stopAuto()
					end
				end
			end)
			autoTicker = ticker
		end
	elseif mode == "on" then
		ns:Print("Channel spike: join the test channel first.")
		return
	else
		ns:Print("Usage: /waysigns spike chan auto on|off")
		return
	end
	ns:Print("Channel spike: auto ping " .. (autoTicker and "on" or "off"))
end

local function setChannelName(name)
	if #name > 31 or not name:match("^[A-Za-z][A-Za-z0-9]*$") or name:lower() == "waysignsnet" then
		ns:Print("Use a test channel name of up to 31 letters or digits, starting with a letter.")
	elseif pendingHide or channel.index() then
		ns:Print("Channel spike: leave the current channel before changing its name.")
	else
		data().name = name
		ns:Print("Channel spike: channel set to " .. name)
	end
end

local function showStatus()
	local db = data()
	local sent, recv = db.sent or {}, db.recv or {}
	local index = channel.index()
	ns:Print(("Channel spike: %s (%s), index=%s, send log=%d, receive log=%d, last result=%s."):format(
		channelName(), index and "joined" or "not joined", tostring(index), #sent, #recv, sendLabel(sent[#sent])))
end

local function matchesChannel(name)
	return type(name) == "string" and name:gsub("^%d+%.%s*", ""):lower() == channelName():lower()
end

local function logNotice(event, ...)
	local baseName = select(9, ...)
	if not (matchesChannel(baseName) or matchesChannel(select(4, ...))) then
		return
	end
	local args = { n = select("#", ...), ... }
	local isSecret = dev.resolve("issecretvalue")
	if type(isSecret) == "function" then
		for i = 1, args.n do
			if isSecret(args[i]) then
				args[i] = "<secret>"
			end
		end
	end
	append("notices", { event = event, time = value("GetServerTime"), args = args }, 100)
	if pendingHide and channel.index() then
		hideChannel(event)
		-- The timer also checks after the client has updated its chat windows.
	end
end

local function receive(event, prefix, text, dist, sender, target, zoneChannelID, localID, name)
	if prefix ~= PREFIX then
		return
	end
	append("recv", {
		event = event, recv = value("GetServerTime"), dist = dist, sender = sender,
		target = target, zoneChannelID = zoneChannelID, localID = localID,
		channelName = name, text = text, myMap = currentMap(),
	}, 500)
	if not data().quiet then
		ns:Print(("Channel spike: %s from %s (%s)"):format(tostring(dist), tostring(sender), tostring(text)))
	end
end

function spike:OnEnable()
	data().prefixResult = capture(invoke("C_ChatInfo.RegisterAddonMessagePrefix", PREFIX))
	for event, handler in pairs({
		CHAT_MSG_ADDON = receive, CHAT_MSG_ADDON_LOGGED = receive,
		CHAT_MSG_CHANNEL_NOTICE = logNotice, CHAT_MSG_CHANNEL_NOTICE_USER = logNotice,
	}) do
		if value("C_EventUtils.IsEventValid", event) ~= false then
			dev.safe(self.RegisterEvent, self, event, handler)
		end
	end
end

function spike:OnDisable()
	stopAuto()
	pendingHide = nil
end

dev.spikes.chan = function(input)
	local command, rest = input:match("^(%S*)%s*(.-)$")
	command = command:lower()
	if command == "join" then
		joinChannel()
	elseif command == "leave" then
		leaveChannel()
	elseif command == "name" then
		setChannelName(rest)
	elseif command == "ping" then
		local count = math.min(10, math.max(1, math.floor(tonumber(rest) or 1)))
		sendChannelPings(count)
	elseif command == "auto" then
		autoPing(rest:lower())
	elseif command == "quiet" then
		local db = data()
		db.quiet = not db.quiet
		ns:Print("Channel spike: quiet " .. (db.quiet and "on" or "off"))
	elseif command == "status" then
		showStatus()
	else
		ns:Print("Usage: /waysigns spike chan join|leave|name|ping|auto|quiet|status")
	end
end

dev.spikes.ping = function(input)
	local dist, target = input:match("^(%S*)%s*(.-)$")
	dist = dist:upper()
	if dist == "WHISPER" and target ~= "" then
		ns:Print("Channel spike: whisper result " .. sendLabel(channel.sendPing(dist, target)))
	elseif (dist == "PARTY" or dist == "RAID" or dist == "GUILD") and target == "" then
		ns:Print("Channel spike: ping result " .. sendLabel(channel.sendPing(dist)))
	else
		ns:Print("Usage: /waysigns spike ping party|raid|guild|whisper <target>")
	end
end
