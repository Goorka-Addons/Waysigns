local ADDON_NAME, ns = ...

local addon = LibStub("AceAddon-3.0"):NewAddon(ns, ADDON_NAME, "AceConsole-3.0", "AceEvent-3.0")
ns.commands = {}

-- Compat: C_AddOns.GetAddOnMetadata exists on modern clients; the global is the legacy name.
local GetAddOnMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata

local SCHEMA_VERSION = 1

local defaults = {
	global = {
		signs = {},
		tombs = {},
		blocked = {},
		hidden = {},
	},
	char = {
		mine = {},
		voted = {},
		lastPlaced = 0,
	},
	profile = {
		enabled = true,
		channels = { party = true, guild = true },
		minimap = true,
		radius = 25,
		minScore = -2,
		showAuthor = true,
		sound = false,
	},
}

function addon:OnInitialize()
	-- Runs once, after SavedVariables are loaded.
	self:RegisterChatCommand("waysigns", "HandleSlashCommand")

	local savedGlobal = type(WaysignsDB) == "table" and WaysignsDB.global
	local version
	if type(savedGlobal) == "table" then
		version = rawget(savedGlobal, "version")
	end
	if version ~= nil and version ~= 0 and version ~= SCHEMA_VERSION then
		-- Opening an incompatible save in AceDB can rewrite it on logout.
		self:SetEnabledState(false)
		return
	end

	self.db = LibStub("AceDB-3.0"):New("WaysignsDB", defaults, true)
	if version ~= SCHEMA_VERSION then
		local global = self.db.global
		-- Clears M0 spike diagnostics. Remove before v1.0.
		global.dev = nil
		global.version = SCHEMA_VERSION
	end
end

function addon:OnEnable()
	-- Runs at PLAYER_LOGIN (or immediately when enabled later).
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
end

function addon:OnDisable()
	-- AceEvent unregisters all events automatically.
end

function addon:PLAYER_ENTERING_WORLD(_event, _isInitialLogin, _isReloadingUi)
	-- Example event handler. Remove or replace.
end

function addon:HandleSlashCommand(input)
	local command, rest = strtrim(input or ""):match("^(%S*)%s*(.-)$")
	command = command:lower()
	if command ~= "" and command ~= "help" and ns.commands[command] then
		ns.commands[command](rest)
		return
	end

	local names = { "help" }
	for name in pairs(ns.commands) do
		if name ~= "help" then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	local version = type(GetAddOnMetadata) == "function" and GetAddOnMetadata(ADDON_NAME, "Version") or "?"
	self:Print(("v%s - commands: /waysigns %s"):format(version or "?", table.concat(names, ", ")))
end
