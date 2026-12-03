local ADDON_NAME, ns = ...

local dev = ns.dev
local spike = ns:NewModule("MapSpike")
local hbd, pins, ticker
local frames = {}
local PIN_CAP, SAMPLE_CAP = 10, 120
local INTERVAL = 0.5

-- Fixed return slots avoid the temporary result table in dev.safe on each distance tick.
local function invoke(fn, ...)
	if type(fn) ~= "function" then
		return
	end
	local ok, a, b, c, d = pcall(fn, ...)
	if ok then
		return a, b, c, d
	end
	dev.push("errors", tostring(a):sub(1, 512), 50)
end

local function library(name)
	return invoke(function()
		local stub = dev.resolve("LibStub")
		return stub and stub(name, true)
	end)
end

local function validPosition(map, x, y)
	return type(map) == "number" and map > 0 and map < math.huge and map == math.floor(map)
		and type(x) == "number" and x >= 0 and x <= 1
		and type(y) == "number" and y >= 0 and y <= 1
end

local function validPin(pin)
	return type(pin) == "table" and validPosition(pin.uiMapID, pin.x, pin.y)
		and type(pin.label) == "string"
end

local function perMille(value)
	return math.floor(value * 1000 + 0.5)
end

local function hideTooltip(frame)
	local tooltip = dev.resolve("GameTooltip")
	if tooltip and tooltip:GetOwner() == frame then
		tooltip:Hide()
	end
end

local function showTooltip(frame)
	local tooltip, pin = dev.resolve("GameTooltip"), frame.waysignsPin
	if not tooltip or not pin then
		return
	end
	tooltip:SetOwner(frame, "ANCHOR_RIGHT")
	tooltip:SetText(ADDON_NAME .. ": " .. pin.label:gsub("|", "||"))
	tooltip:AddLine(("Map %d - %d / %d per-mille"):format(pin.uiMapID, perMille(pin.x), perMille(pin.y)))
	tooltip:Show()
end

local function createIcon()
	local createFrame = dev.resolve("CreateFrame")
	if type(createFrame) ~= "function" then
		return
	end
	local frame = createFrame("Frame", nil, dev.resolve("UIParent"))
	frame:SetSize(16, 16)
	frame:EnableMouse(true)
	local texture = frame:CreateTexture(nil, "ARTWORK")
	texture:SetAllPoints(frame)
	texture:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
	frame:SetScript("OnEnter", function(self) invoke(showTooltip, self) end)
	frame:SetScript("OnLeave", function(self) invoke(hideTooltip, self) end)
	frame:SetScript("OnHide", function(self) invoke(hideTooltip, self) end)
	frame:Hide()
	return frame
end

local function removeIcons()
	if type(pins) == "table" then
		invoke(pins.RemoveAllWorldMapIcons, pins, spike)
		invoke(pins.RemoveAllMinimapIcons, pins, spike)
	end
	for _, pair in pairs(frames) do
		for _, frame in pairs(pair) do
			invoke(frame.Hide, frame)
			frame.waysignsPin = nil
		end
	end
end

local function refresh()
	removeIcons()
	local saved = dev.db().pins
	if type(saved) ~= "table" then
		return
	end
	while #saved > PIN_CAP do
		table.remove(saved, 1)
	end
	for i, pin in ipairs(saved) do
		if validPin(pin) then
			pin.label = pin.label:sub(1, 128)
			pin.worldMapAdded, pin.minimapAdded = false, false
			if type(pins) == "table" then
				local pair = frames[i] or {}
				frames[i] = pair
				-- HBD reparents icons: a single frame cannot belong to both maps.
				pair.world = pair.world or invoke(createIcon)
				pair.minimap = pair.minimap or invoke(createIcon)
				if pair.world then
					pair.world.waysignsPin = pin
					pin.worldMapAdded = invoke(pins.AddWorldMapIconMap, pins, spike,
						pair.world, pin.uiMapID, pin.x, pin.y, 0) == true
				end
				if pair.minimap then
					pair.minimap.waysignsPin = pin
					pin.minimapAdded = invoke(pins.AddMinimapIconMap, pins, spike,
						pair.minimap, pin.uiMapID, pin.x, pin.y, false, false) == true
				end
			else
				pin.worldMapAdded, pin.minimapAdded = false, false
			end
		end
	end
end

local function placePin(label)
	local map = invoke(dev.resolve("C_Map.GetBestMapForUnit"), "player")
	local x, y
	if map then
		local vector = invoke(dev.resolve("C_Map.GetPlayerMapPosition"), map, "player")
		if vector then
			x, y = invoke(function() return vector:GetXY() end)
		end
	end
	local hx, hy, hm
	if type(hbd) == "table" then
		hx, hy, hm = invoke(hbd.GetPlayerZonePosition, hbd)
	end
	local pin = {
		label = label ~= "" and label:sub(1, 128) or "Test pin",
		cMap = { uiMapID = map, x = x, y = y },
		hbd = { uiMapID = hm, x = hx, y = hy },
	}
	if validPosition(map, x, y) then
		pin.uiMapID, pin.x, pin.y, pin.source = map, x, y, "C_Map"
	elseif validPosition(hm, hx, hy) then
		pin.uiMapID, pin.x, pin.y, pin.source = hm, hx, hy, "HBD"
	else
		ns:Print("Pin not placed: player position unavailable from C_Map and HBD.")
		return
	end
	dev.push("pins", pin, PIN_CAP)
	refresh()
	ns:Print(("Pin saved: %s, map=%d, %d/%d per-mille; world map=%s, minimap=%s."):format(
		pin.label:gsub("|", "||"), pin.uiMapID, perMille(pin.x), perMille(pin.y),
		tostring(pin.worldMapAdded == true), tostring(pin.minimapAdded == true)))
end

local function stopDistance()
	if ticker then
		invoke(ticker.Cancel, ticker)
		ticker = nil
	end
end

local function toggleDistance()
	if ticker then
		stopDistance()
		ns:Print("Distance sampling stopped.")
		return
	end
	local saved = dev.db().pins
	if type(saved) ~= "table" or #saved == 0 then
		ns:Print("Place a test pin first: /waysigns spike pin [label].")
		return
	end
	local newTicker = dev.resolve("C_Timer.NewTicker")
	if type(newTicker) ~= "function" or type(hbd) ~= "table"
		or type(hbd.GetPlayerZonePosition) ~= "function" or type(hbd.GetZoneDistance) ~= "function" then
		ns:Print("Distance sampling unavailable: C_Timer.NewTicker or HBD API missing.")
		return
	end
	-- Initialise lists before ticking; the sample is the only table allocated in our tick.
	local db = dev.db()
	db.dist = type(db.dist) == "table" and db.dist or {}
	db.errors = type(db.errors) == "table" and db.errors or {}
	local count = 0
	ticker = invoke(newTicker, INTERVAL, function()
		local ok, err = pcall(function()
			count = count + 1
			local sample = { elapsed = count * INTERVAL, status = "position-unavailable" }
			local x, y, map = invoke(hbd.GetPlayerZonePosition, hbd)
			sample.uiMapID, sample.x, sample.y = map, x, y
			if validPosition(map, x, y) then
				sample.status = "distance-unavailable"
				local current = dev.db().pins
				for i = 1, type(current) == "table" and #current or 0 do
					local pin = current[i]
					if validPin(pin) then
						local distance = invoke(hbd.GetZoneDistance, hbd, map, x, y, pin.uiMapID, pin.x, pin.y)
						if type(distance) == "number" and distance >= 0 and distance < math.huge
							and (not sample.yards or distance < sample.yards) then
							sample.yards, sample.pinIndex, sample.label = distance, i, pin.label
							sample.pinMapID, sample.status = pin.uiMapID, "ok"
						end
					end
				end
			end
			dev.push("dist", sample, SAMPLE_CAP)
			if sample.yards then
				ns:Print(("Nearest pin: %.1f yd (%s)."):format(sample.yards, sample.label:gsub("|", "||")))
			else
				ns:Print("Distance: " .. sample.status .. ".")
			end
		end)
		if not ok then
			dev.push("errors", tostring(err):sub(1, 512), 50)
		end
		if not ok or count >= SAMPLE_CAP then
			stopDistance()
			ns:Print(ok and "Distance sampling stopped after 60 seconds." or "Distance sampling stopped after an error.")
		end
	end)
	ns:Print(ticker and "Distance sampling started (0.5 s, max 60 s)." or "Distance ticker could not be created.")
end

function spike:OnEnable()
	hbd, pins = library("HereBeDragons-2.0"), library("HereBeDragons-Pins-2.0")
	refresh()
end

function spike:OnDisable()
	stopDistance()
	removeIcons()
end

-- Shared subcommand table lets later spikes extend /waysigns spike without replacing it.
dev.spikes = dev.spikes or {}
dev.spikes.pin = placePin
dev.spikes.pins = function(rest)
	if rest:lower() == "clear" then
		stopDistance()
		removeIcons()
		dev.db().pins = {}
		ns:Print("Test pins cleared; distance sampling stopped.")
	else
		ns:Print("Usage: /waysigns spike pins clear")
	end
end
dev.spikes.dist = toggleDistance

ns.commands.spike = function(input)
	local command, rest = input:match("^(%S*)%s*(.-)$")
	local handler = dev.spikes[command:lower()]
	if handler then
		invoke(handler, rest)
	else
		ns:Print("Map spike: /waysigns spike pin [label] | pins clear | dist")
	end
end
