-- Waysigns - core module.
-- Every file receives (addonName, namespace) from the client. Share state via `ns`,
-- never via globals (the only global is the SavedVariables table WaysignsDB).
local ADDON_NAME, ns = ...

local addon = LibStub("AceAddon-3.0"):NewAddon(ns, ADDON_NAME, "AceConsole-3.0", "AceEvent-3.0")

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
	local command = strtrim(input or ""):lower()
	if command == "" or command == "help" then
		self:Print(("v%s - commands: /waysigns help"):format(GetAddOnMetadata(ADDON_NAME, "Version") or "?"))
	else
		self:Print(("Unknown command: %s"):format(command))
	end
end
