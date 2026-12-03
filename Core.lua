local ADDON_NAME, ns = ...

local addon = LibStub("AceAddon-3.0"):NewAddon(ns, ADDON_NAME, "AceConsole-3.0", "AceEvent-3.0")
ns.commands = {}

-- Compat: C_AddOns.GetAddOnMetadata exists on modern clients; the global is the legacy name.
local GetAddOnMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata

local defaults = {
	profile = {
		enabled = true,
	},
}

function addon:OnInitialize()
	-- Runs once, after SavedVariables are loaded.
	self.db = LibStub("AceDB-3.0"):New("WaysignsDB", defaults, true)
	-- Clears M0 spike diagnostics. Remove before v1.0.
	self.db.global.dev = nil
	self:RegisterChatCommand("waysigns", "HandleSlashCommand")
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
