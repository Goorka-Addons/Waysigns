local ADDON_NAME, ns = ...

local libraries = {
	"LibStub/LibStub.lua",
	"CallbackHandler-1.0/CallbackHandler-1.0.lua",
	"AceAddon-3.0/AceAddon-3.0.lua",
	"AceEvent-3.0/AceEvent-3.0.lua",
	"AceDB-3.0/AceDB-3.0.lua",
	"AceConsole-3.0/AceConsole-3.0.lua",
	"AceLocale-3.0/AceLocale-3.0.lua",
	"AceComm-3.0/ChatThrottleLib.lua",
	"AceComm-3.0/AceComm-3.0.lua",
}

local addonSources = {}
for line in io.lines("Waysigns.toc") do
	local path = line:match("^([^#]+%.lua)%s*$")
	if path then addonSources[#addonSources + 1] = path:gsub("\\", "/") end
end

local World, Client = {}, {}
World.__index, Client.__index = World, Client

local function pack(...)
	return { n = select("#", ...), ... }
end

local function wipe(tbl)
	for key in pairs(tbl) do
		tbl[key] = nil
	end
	return tbl
end

local function addTimer(client, delay, callback, repeatInterval)
	local timer = {
		due = client.world.time + delay, callback = callback, interval = repeatInterval,
		Cancel = function(self) self.cancelled = true end,
	}
	client.timers[#client.timers + 1] = timer
	return timer
end

function Client:fire(event, ...)
	for _, frame in ipairs(self.frames) do
		if frame.events[event] and frame.scripts.OnEvent then
			frame.scripts.OnEvent(frame, event, ...)
		end
	end
end

function Client:setLockdown(state)
	self.lockdown = state
	self:fire("ADDON_RESTRICTION_STATE_CHANGED", state)
end

function Client:command(input)
	assert(self.env.SLASH_ACECONSOLE_WAYSIGNS1 == "/waysigns", "Slash command was not registered")
	self.env.SlashCmdList.ACECONSOLE_WAYSIGNS(input)
	self:assertNoErrors()
end

function Client:assertNoErrors()
	assert(#self.errors == 0, table.concat(self.errors, "\n"))
end

function Client:disconnect()
	self:fire("PLAYER_LOGOUT")
	self.world.clients[self.name] = nil
	return self.env.WaysignsDB
end

function World:advance(seconds)
	local untilTime = self.time + seconds
	while self.time < untilTime do
		local elapsed = math.min(0.1, untilTime - self.time)
		self.time = self.time + elapsed
		for _, client in pairs(self.clients) do
			for i = #client.timers, 1, -1 do
				local timer = client.timers[i]
				if not timer.cancelled and timer.due <= self.time then
					if timer.interval then
						timer.due = timer.due + timer.interval
					else
						timer:Cancel()
					end
					timer.callback()
				end
				if timer.cancelled then
					table.remove(client.timers, i)
				end
			end
			for _, frame in ipairs(client.frames) do
				if frame.visible and frame.scripts.OnUpdate then
					frame.scripts.OnUpdate(frame, elapsed)
				end
			end
			client:assertNoErrors()
		end
	end
end

local function sameGroup(a, b, field)
	return a[field] ~= nil and a[field] == b[field]
end

function World:send(sender, prefix, text, distribution, target)
	local results = self.results
	self.traffic[#self.traffic + 1] = { sender = sender.name, prefix = prefix, text = text, dist = distribution, target = target }
	if sender.lockdown then
		-- Capture the attempted API call even if the addon's safe wrapper handles the error.
		self.lockdownSends = self.lockdownSends + 1
		return results.GeneralError
	end
	if sender.nextResult then
		local result = sender.nextResult
		sender.nextResult = nil
		return result
	end
	local deliver
	if distribution == "CHANNEL" then
		if not sender.channel or target ~= sender.channelIndex then return results.GeneralError end
		deliver = function(peer)
			return peer.channel == sender.channel and peer.faction == sender.faction
				and (not self.channelReach or self.channelReach(sender, peer))
		end
	elseif distribution == "PARTY" or distribution == "RAID" or distribution == "GUILD" then
		local field = distribution:lower()
		if not sender[field] then return results.NotInGroup end
		deliver = function(peer) return sameGroup(sender, peer, field) end
	elseif distribution == "WHISPER" then
		if not self.clients[target] then return results.GeneralError end
		deliver = function(peer) return peer.name == target end
	else
		error("Unexpected distribution " .. tostring(distribution))
	end
	for _, peer in pairs(self.clients) do
		if peer.prefixes[prefix] and deliver(peer) then
			local onChannel = distribution == "CHANNEL"
			peer:fire("CHAT_MSG_ADDON", prefix, text, distribution, sender.name, target,
				onChannel and 0 or nil, onChannel and peer.channelIndex or nil, onChannel and peer.channel or nil)
		end
	end
	return results.Success
end

local Frame = {}
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() wipe(self.events) end
function Frame:SetScript(script, handler) self.scripts[script] = handler end
function Frame:Show() self.visible = true end
function Frame:Hide() self.visible = false end

local function addApi(client, options)
	local world = client.world
	local env = setmetatable({}, { __index = _G })
	local window = { channels = {}, AddMessage = function(_, text) client.chat[#client.chat + 1] = text end }
	env._G = env
	env.table = setmetatable({ wipe = wipe }, { __index = table })
	env.wipe, env.format = wipe, string.format
	env.strtrim = function(value) return (value:gsub("^%s+", ""):gsub("%s+$", "")) end
	env.securecallfunction = function(fn, ...) return fn(...) end
	env.geterrorhandler = function()
		return function(message) client.errors[#client.errors + 1] = debug.traceback(tostring(message), 2) end
	end
	-- WoW's xpcall forwards arguments. Stock Lua 5.1's xpcall takes two parameters.
	env.xpcall = function(fn, handler, ...)
		local arguments = pack(...)
		return xpcall(function() return fn(unpack(arguments, 1, arguments.n)) end, handler)
	end
	env.hooksecurefunc = function(object, method, hook)
		if type(object) == "string" then
			object, method, hook = env, object, method
		end
		local original = assert(object[method], method)
		object[method] = function(...)
			local result = pack(original(...))
			hook(...)
			return unpack(result, 1, result.n)
		end
	end
	env.WaysignsDB = options.saved
	env.SlashCmdList, env.BlizzardEarlyLoadAddons = {}, {}
	env.C_AddOns = { GetAddOnMetadata = function() return "test" end }
	env.IsLoggedIn = function() return client.loggedIn end
	env.GetRealmName = function() return "Forever" end
	env.UnitName = function() return client.name:match("^[^-]+") end
	env.UnitClass = function() return "Warrior", "WARRIOR" end
	env.UnitRace = function() return "Human", "Human" end
	env.UnitFactionGroup = function() return client.faction end
	env.GetLocale = function() return options.locale or "enUS" end
	env.GetCurrentRegion = function() return 3 end
	env.GetCurrentRegionName = function() return "EU" end
	env.GetTime = function() return world.time end
	if not options.noServerTime then
		env.GetServerTime = function()
			if options.clockAfterLogin and not client.loggedIn then return nil end
			return 1764590000 + math.floor(world.time)
		end
	end
	env.GetFramerate = function() return 60 end
	env.Ambiguate = function(name) return name end
	env.InCombatLockdown = function() return client.combat end
	env.IsInGroup = function() return client.party ~= nil or client.raid ~= nil end
	env.IsInInstance = function() return client.instance ~= nil, client.instance or "none" end
	env.C_Map = { GetBestMapForUnit = function() return client.map end }
	env.C_EventUtils = { IsEventValid = function(event) return event ~= options.invalidEvent end }
	env.Enum = { SendAddonMessageResult = world.results }
	env.C_Timer = {
		After = function(delay, callback) addTimer(client, delay, callback) end,
		NewTicker = function(delay, callback) return addTimer(client, delay, callback, delay) end,
	}
	env.C_ChatInfo = {
		InChatMessagingLockdown = function() return client.lockdown end,
		RegisterAddonMessagePrefix = function(prefix)
			client.prefixes[prefix] = true
			return world.results.Success
		end,
		SendAddonMessage = function(...) return world:send(client, ...) end,
		SendAddonMessageLogged = function(...) return world:send(client, ...) end,
		SendChatMessage = function() end,
	}
	env.C_BattleNet = { SendGameData = function() end }
	env.CreateFrame = function(_, name)
		local frame = setmetatable({ events = {}, scripts = {}, visible = true }, { __index = Frame })
		client.frames[#client.frames + 1] = frame
		if name then env[name] = frame end
		return frame
	end
	env.DEFAULT_CHAT_FRAME, env.ChatFrame1, env.NUM_CHAT_WINDOWS = window, window, 1
	env.ChatFrame_RemoveChannel = function(frame, name) frame.channels[name] = nil end
	env.JoinTemporaryChannel = function(name)
		addTimer(client, 0.25, function()
			client.channel = name
			window.channels[name] = true
			client:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", nil, nil, name, nil, nil, nil, nil, name)
		end)
	end
	env.LeaveChannelByName = function(name)
		if client.channel == name then client.channel = nil end
		window.channels[name] = nil
	end
	env.GetChannelName = function(name) return client.channel == name and client.channelIndex or 0 end
	env.GetChannelList = function() return client.channelIndex, client.channel, false end
	env.GetChatWindowChannels = function() return next(window.channels) end
	return env
end

function World:connect(name, options, addonFiles)
	options = options or {}
	assert(not self.clients[name], "Duplicate client " .. name)
	local client = setmetatable({
		name = name, world = self, frames = {}, timers = {}, prefixes = {}, chat = {}, errors = {},
		channelIndex = options.index or 1, map = options.map or 1456, faction = options.faction or "Alliance",
		party = options.party, raid = options.raid, guild = options.guild, lockdown = false,
	}, Client)
	local env = addApi(client, options)
	client.env, client.addon = env, {}
	self.clients[name] = client
	for _, file in ipairs(libraries) do
		setfenv(assert(loadfile(ns.libs .. "/" .. file)), env)()
	end
	for _, file in ipairs(addonSources) do
		setfenv(assert(loadfile(file)), env)(ADDON_NAME, client.addon)
	end
	for _, file in ipairs(addonFiles or {}) do
		setfenv(assert(loadfile(file)), env)(ADDON_NAME, client.addon)
	end
	client:fire("ADDON_LOADED", ADDON_NAME)
	client.loggedIn = true
	client:fire("PLAYER_LOGIN")
	client:fire("PLAYER_ENTERING_WORLD", true, false)
	client:assertNoErrors()
	return client
end

function ns.newWorld()
	return setmetatable({
		clients = {}, time = 0, traffic = {}, lockdownSends = 0,
		results = { Success = 0, AddonMessageThrottle = 3, NotInGroup = 5, GeneralError = 9 },
	}, World)
end
