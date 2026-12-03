local ADDON_NAME, ns = ...

local dev = ns.dev
local spike = ns:NewModule("SettingsSpike")
local dialog

local options = {
	type = "group",
	name = ADDON_NAME,
	args = {
		description = {
			type = "description",
			name = "Use this panel to test Waysigns settings and profile registration.",
			order = 1,
		},
		toggle = {
			type = "toggle",
			name = "Test toggle",
			order = 2,
			get = function() return dev.db().toggle == true end,
			set = function(_, value) dev.db().toggle = value end,
		},
	},
}

local function addCategory(app, name, parent)
	local ok, frame, categoryID = dev.safe(dialog.AddToBlizOptions, dialog, app, name, parent)
	return {
		registered = ok and frame ~= nil,
		frameName = ok and frame and frame.name or nil,
		categoryID = ok and categoryID or nil,
	}
end

function spike:OnInitialize()
	local settings = {}
	dev.db().settings = settings
	local config = LibStub("AceConfig-3.0", true)
	dialog = LibStub("AceConfigDialog-3.0", true)
	if not (config and dialog) then
		return
	end

	settings.optionsRegistered = dev.safe(config.RegisterOptionsTable, config, ADDON_NAME, options)
	if not settings.optionsRegistered then
		return
	end
	settings.main = addCategory(ADDON_NAME, ADDON_NAME)

	local dbOptions = LibStub("AceDBOptions-3.0", true)
	if dbOptions and settings.main.registered then
		local ok, profileOptions = dev.safe(dbOptions.GetOptionsTable, dbOptions, ns.db)
		local app = ADDON_NAME .. "_Profiles"
		if ok and dev.safe(config.RegisterOptionsTable, config, app, profileOptions) then
			settings.profiles = addCategory(app, "Profiles", ADDON_NAME)
		end
	end
end

local function openOptions()
	if not ns.db then
		return
	end
	local settings = dev.db().settings
	local categoryID = settings.main and settings.main.categoryID
	local openCategory = dev.resolve("Settings.OpenToCategory")
	if InCombatLockdown and InCombatLockdown() then
		settings.lastOpen = "combat"
	elseif categoryID and type(openCategory) == "function" and dev.safe(openCategory, categoryID) then
		settings.lastOpen = "Settings.OpenToCategory"
	elseif settings.optionsRegistered and dev.safe(dialog.Open, dialog, ADDON_NAME) then
		settings.lastOpen = "AceConfigDialog.Open"
	else
		settings.lastOpen = "unavailable"
	end
	ns:Print("Settings spike: " .. settings.lastOpen)
end

dev.spikes.options = openOptions

function Waysigns_OnAddonCompartmentClick(addonName, button)
	if ns.db then
		dev.push("compartment", { addon = addonName, button = button }, 10)
		openOptions()
	end
end
