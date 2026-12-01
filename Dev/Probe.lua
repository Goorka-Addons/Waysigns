local ADDON_NAME, ns = ...

local dev = ns.dev

local apiNames = {
	"C_ChatInfo.SendAddonMessage", "C_ChatInfo.RegisterAddonMessagePrefix",
	"C_ChatInfo.IsAddonMessagePrefixRegistered", "C_ChatInfo.InChatMessagingLockdown",
	"C_EventUtils.IsEventValid", "Enum.SendAddonMessageResult",
	"C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "C_Map.GetMapInfo",
	"GetServerTime", "JoinTemporaryChannel", "JoinChannelByName", "LeaveChannelByName",
	"GetChannelName", "GetChannelList", "GetChatWindowChannels", "ChatFrame_RemoveChannel",
	"ChatFrameUtil.RemoveChannel", "Settings.RegisterCanvasLayoutCategory",
	"Settings.OpenToCategory", "InterfaceOptions_AddCategory", "AddonCompartmentFrame",
	"C_AddOns.GetAddOnMetadata", "GetCurrentRegion", "GetCurrentRegionName",
	"GetRealmName", "GetNormalizedRealmName", "UnitFullName", "C_GameRules.IsHardcoreActive",
	"C_Spell.GetSpellInfo", "GetSpellInfo", "C_Item.GetItemInfo", "GetItemInfo",
	"bit.bxor", "bit.band", "bit.lshift", "C_Timer.NewTicker", "IsInInstance",
	"GetQuestLink", "C_QuestLog.GetTitleForQuestID", "WorldMapFrame.AddDataProvider",
	"MapCanvasDataProviderMixin", "MapCanvasPinMixin",
	-- Also report APIs used by the probe itself.
	"GetBuildInfo", "GetLocale", "time", "date", "UnitName", "UnitFactionGroup", "IsInGuild",
	"GetAddOnMetadata",
}

local eventNames = {
	"CHAT_MSG_ADDON", "CHAT_MSG_ADDON_LOGGED", "ADDON_RESTRICTION_STATE_CHANGED",
	"CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHANNEL_UI_UPDATE",
	"PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_START", "ENCOUNTER_END",
}

local libNames = {
	"CallbackHandler-1.0", "AceAddon-3.0", "AceEvent-3.0", "AceTimer-3.0", "AceDB-3.0",
	"AceDBOptions-3.0", "AceConsole-3.0", "AceComm-3.0", "AceLocale-3.0", "AceGUI-3.0",
	"AceConfig-3.0", "AceConfigRegistry-3.0", "AceConfigCmd-3.0", "AceConfigDialog-3.0",
	"HereBeDragons-2.0", "HereBeDragons-Pins-2.0",
}

-- Preserve every return, including nil holes and trailing nils, in SavedVariables.
local function pack(...)
	return { n = select("#", ...), ... }
end

local function invoke(safe, fn, ...)
	if type(fn) ~= "function" then
		return
	end
	local result = pack(safe(fn, ...))
	if result[1] then
		return unpack(result, 2, result.n)
	end
end

local function call(name, ...)
	return invoke(dev.safe, dev.resolve(name), ...)
end

local function library(name, safe)
	-- LibStub has a __call metamethod rather than being a plain function.
	return invoke(safe, function()
		local stub = dev.resolve("LibStub")
		if stub then
			return stub(name, true)
		end
	end)
end

local function collectPosition(safe)
	local position = { instance = pack(invoke(safe, dev.resolve("IsInInstance"))) }
	position.uiMapID = invoke(safe, dev.resolve("C_Map.GetBestMapForUnit"), "player")
	if position.uiMapID then
		local info = invoke(safe, dev.resolve("C_Map.GetMapInfo"), position.uiMapID)
		if type(info) == "table" then
			position.mapName, position.mapType = info.name, info.mapType
		end
		local vector = invoke(safe, dev.resolve("C_Map.GetPlayerMapPosition"), position.uiMapID, "player")
		if vector then
			position.x, position.y = invoke(safe, function()
				if type(vector.GetXY) == "function" then
					return vector:GetXY()
				end
			end)
		end
		if type(position.x) == "number" and type(position.y) == "number" then
			position.perMilleX = math.floor(position.x * 1000 + 0.5)
			position.perMilleY = math.floor(position.y * 1000 + 0.5)
		end
	end

	local hbd = library("HereBeDragons-2.0", safe)
	if type(hbd) == "table" then
		position.hbdZone = pack(invoke(safe, hbd.GetPlayerZonePosition, hbd))
		position.hbdWorld = pack(invoke(safe, hbd.GetPlayerWorldPosition, hbd))
	end
	return position
end

local function positionLine(position)
	return ("Position: map=%s (%s), x=%s y=%s, per-mille=%s/%s, instance=%s/%s"):format(
		tostring(position.uiMapID), tostring(position.mapName), tostring(position.x), tostring(position.y),
		tostring(position.perMilleX), tostring(position.perMilleY),
		tostring(position.instance[1]), tostring(position.instance[2]))
end

local function collectLibraries()
	local libs, count = {}, 0
	local stubMinor = dev.resolve("LibStub.minor")
	libs.LibStub = type(stubMinor) == "number" and stubMinor or false
	if libs.LibStub then
		count = count + 1
	end
	for _, name in ipairs(libNames) do
		local lib, minor = library(name, dev.safe)
		libs[name] = lib and minor or false
		if libs[name] then
			count = count + 1
		end
	end
	local ctlVersion = dev.resolve("ChatThrottleLib.version")
	libs.ChatThrottleLib = type(ctlVersion) == "number" and ctlVersion or false
	if libs.ChatThrottleLib then
		count = count + 1
	end
	return libs, count
end

ns.commands.probe = function(label)
	if label:lower() == "pos" then
		-- Read-only shortcut: even failed calls do not write an error log.
		ns:Print(positionLine(collectPosition(pcall)))
		return
	end

	local probe = {
		meta = {
			label = label:sub(1, 128),
			date = call("date", "%Y-%m-%d %H:%M:%S"),
			build = pack(call("GetBuildInfo")),
			projectID = dev.resolve("WOW_PROJECT_ID"),
			locale = call("GetLocale"),
			serverTime = call("GetServerTime"),
			time = call("time"),
			addonVersion = call("C_AddOns.GetAddOnMetadata", ADDON_NAME, "Version")
				or call("GetAddOnMetadata", ADDON_NAME, "Version"),
		},
		api = {},
		events = {},
		lockdown = call("C_ChatInfo.InChatMessagingLockdown"),
		identity = {
			unitName = pack(call("UnitName", "player")),
			unitFullName = pack(call("UnitFullName", "player")),
			realmName = call("GetRealmName"),
			normalizedRealmName = call("GetNormalizedRealmName"),
			faction = pack(call("UnitFactionGroup", "player")),
			region = call("GetCurrentRegion"),
			regionName = call("GetCurrentRegionName"),
			inGuild = call("IsInGuild"),
		},
		acedb = { keys = {}, profile = invoke(dev.safe, ns.db.GetCurrentProfile, ns.db) },
		position = collectPosition(dev.safe),
	}
	for key, value in pairs(ns.db.keys or {}) do
		probe.acedb.keys[key] = value
	end

	local missing, shown = 0, {}
	for _, name in ipairs(apiNames) do
		local value = dev.resolve(name)
		probe.api[name] = value ~= nil
		if value == nil then
			missing = missing + 1
			if #shown < 10 then
				shown[#shown + 1] = name
			end
		end
	end
	for _, name in ipairs(eventNames) do
		local valid = call("C_EventUtils.IsEventValid", name)
		if type(valid) == "boolean" then
			probe.events[name] = valid
		else
			probe.events[name] = "unknown"
		end
	end
	local libCount
	probe.libs, libCount = collectLibraries()
	dev.push("probes", probe, 20)
	ns:Print(("Probe saved: build=%s, missing APIs=%d%s, libraries=%d/%d. %s"):format(
		tostring(probe.meta.build[2]), missing,
		#shown > 0 and (" (" .. table.concat(shown, ", ") .. ")") or "",
		libCount, #libNames + 2, positionLine(probe.position)))
end
