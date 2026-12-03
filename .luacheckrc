-- luacheck config: https://luacheck.readthedocs.io
std = "lua51"
max_line_length = false
codes = true

exclude_files = {
	"Libs/",
	".release/",
}

ignore = {
	"212/self",  -- unused argument 'self' (method style)
	"21./_.*",   -- unused variables/arguments prefixed with '_'
}

-- Globals this addon WRITES. Keep minimal (SavedVariables, SLASH_*, bindings).
globals = {
	"WaysignsDB",
	"Waysigns_OnAddonCompartmentClick",
}

-- WoW API / Lua extensions this addon READS. Add every new global you use.
read_globals = {
	-- Libraries
	"LibStub",

	-- WoW Lua extensions
	"_G",
	"strtrim", "strsplit", "strjoin", "format", "tinsert", "tremove", "wipe",

	-- Frames / UI
	"CreateFrame", "UIParent", "GameTooltip",

	-- API
	"C_AddOns", "GetAddOnMetadata", "C_Timer", "GetBuildInfo",
	"InCombatLockdown", "UnitName", "UnitClass", "UnitLevel", "GetTime",
	"WOW_PROJECT_ID",
}
