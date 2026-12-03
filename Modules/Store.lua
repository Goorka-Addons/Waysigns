local ADDON_NAME, ns = ... -- luacheck: ignore 211/ADDON_NAME

local Codec = ns.Codec
local Store = ns:NewModule("Store")
ns.Store = Store

local DAY = 24 * 60 * 60
local PLACE_INTERVAL = 30
local OWN_LIMIT = 20
local AUTHOR_MAP_LIMIT = 5
local AUTHOR_LIMIT = 30
local MAP_LIMIT = Codec.MAP_LIMIT
local GLOBAL_LIMIT = 5000

local function serverTime()
	if type(GetServerTime) ~= "function" then return nil end
	local now = GetServerTime()
	if type(now) == "number" and now > 0 and now < math.huge then return now end
end

local function voteCount(votes)
	local count = 0
	for _, vote in pairs(votes) do
		if vote == 1 then count = count + 1 end
	end
	return count
end

local function score(sign)
	return voteCount(sign.up) - voteCount(sign.dn)
end

local function expiresAt(sign)
	return sign.ts + DAY * math.min(60, 14 + math.max(0, score(sign)))
end

local function older(first, second)
	if first.ts ~= second.ts then return first.ts < second.ts end
	return first.id < second.id
end

local function worse(first, second)
	local firstScore, secondScore = score(first), score(second)
	if firstScore ~= secondScore then return firstScore < secondScore end
	return older(first, second)
end

local function tableOrEmpty(value)
	return type(value) == "table" and value or {}
end

local function normalize(data)
	local wire, reason = Codec.Encode("S", data)
	if not wire then return nil, reason end
	local sign = Codec.Decode(wire)
	sign.kind = nil
	sign.up, sign.dn = {}, {}
	return sign, wire
end

local function sortMine(mine, byID)
	table.sort(mine, function(first, second)
		return older(byID[first], byID[second])
	end)
end

function Store:OnInitialize()
	if not ns.db or self.byID then return end
	local now = serverTime()
	if not now then return end

	self.global, self.char = ns.db.global, ns.db.char
	self.characters = ns.db.sv.char
	self.byID, self.byAuthor, self.mapCounts = {}, {}, {}
	self.count, self.counter = 0, 0
	self.nextExpiry = math.huge

	local retained = {}
	for map, bucket in pairs(tableOrEmpty(self.global.signs)) do
		for id, data in pairs(tableOrEmpty(bucket)) do
			local sign = normalize(data)
			if sign and sign.m == map and sign.id == id and sign.ts <= now then
				sign.up, sign.dn = tableOrEmpty(data.up), tableOrEmpty(data.dn)
				sign.v = data.v == true
				if now < expiresAt(sign) then retained[#retained + 1] = sign end
			end
		end
	end
	-- Restore the best records first. The map breaks ties for duplicate saved IDs.
	table.sort(retained, function(first, second)
		if worse(second, first) then return true end
		return not worse(first, second) and first.m < second.m
	end)
	self.global.signs = {}
	for _, sign in ipairs(retained) do
		if self.count == GLOBAL_LIMIT then break end
		if not self.byID[sign.id] and (self.mapCounts[sign.m] or 0) < MAP_LIMIT then
			self:Index(sign)
		end
	end

	for _, character in pairs(self.characters) do
		if type(character) == "table" and (character == self.char or type(character.mine) == "table") then
			local mine, seen = {}, {}
			for _, id in ipairs(tableOrEmpty(character.mine)) do
				if self.byID[id] and not seen[id] then
					mine[#mine + 1], seen[id] = id, true
				end
			end
			sortMine(mine, self.byID)
			character.mine = mine
			while #mine > OWN_LIMIT do self:Drop(self.byID[mine[1]]) end
		end
	end
end

function Store:OnEnable()
	-- The server clock can become available after SavedVariables load.
	self:OnInitialize()
end

function Store:Index(sign)
	local id, map, author = sign.id, sign.m, sign.a
	local bucket, authored = self.global.signs[map] or {}, self.byAuthor[author] or {}
	bucket[id], authored[id], self.byID[id] = sign, sign, sign
	self.global.signs[map], self.byAuthor[author] = bucket, authored
	self.count = self.count + 1
	self.mapCounts[map] = (self.mapCounts[map] or 0) + 1
	self.nextExpiry = math.min(self.nextExpiry, expiresAt(sign))
end

function Store:Drop(sign)
	local id, map, author = sign.id, sign.m, sign.a
	local bucket, authored = self.global.signs[map], self.byAuthor[author]
	bucket[id], authored[id], self.byID[id] = nil, nil, nil
	self.count = self.count - 1
	self.mapCounts[map] = self.mapCounts[map] - 1
	if self.mapCounts[map] == 0 then self.global.signs[map], self.mapCounts[map] = nil, nil end
	if not next(authored) then self.byAuthor[author] = nil end

	for _, character in pairs(self.characters) do
		local mine = type(character) == "table" and character.mine
		if type(mine) == "table" then
			for index = #mine, 1, -1 do
				if mine[index] == id then table.remove(mine, index) end
			end
		end
	end
end

function Store:PruneExpired(now)
	if now < self.nextExpiry then return end
	self.nextExpiry = math.huge
	for _, sign in pairs(self.byID) do
		local expiry = expiresAt(sign)
		if now >= expiry then
			self:Drop(sign)
		else
			self.nextExpiry = math.min(self.nextExpiry, expiry)
		end
	end
end

function Store:Get(id, map)
	local now = serverTime()
	if not self.byID or not now then return nil end
	self:PruneExpired(now)
	local sign = self.byID[id]
	if sign and (map == nil or map == sign.m) then return sign end
end

function Store:Remove(id, map)
	local sign = self:Get(id, map)
	if not sign then return false end
	self:Drop(sign)
	return true
end

local function worst(candidate, existing, retiring)
	for _, sign in pairs(existing) do
		if sign ~= retiring and worse(sign, candidate) then candidate = sign end
	end
	return candidate
end

function Store:Retain(sign, retiring)
	local map = sign.m
	local mapCount = (self.mapCounts[map] or 0) - (retiring and retiring.m == map and 1 or 0)
	local total = self.count - (retiring and 1 or 0)
	local victim
	if mapCount >= MAP_LIMIT then
		victim = worst(sign, self.global.signs[map], retiring)
	elseif total >= GLOBAL_LIMIT then
		victim = worst(sign, self.byID, retiring)
	end
	if victim == sign then return nil, "evicted" end
	if retiring then self:Drop(retiring) end
	if victim then self:Drop(victim) end
	self:Index(sign)
	return sign
end

function Store:AuthorLimit(sign)
	local total, onMap = 0, 0
	for _, other in pairs(self.byAuthor[sign.a] or {}) do
		total = total + 1
		if other.m == sign.m then onMap = onMap + 1 end
		if math.abs(sign.ts - other.ts) < PLACE_INTERVAL then return "author interval" end
	end
	if onMap >= AUTHOR_MAP_LIMIT then return "author map limit" end
	if total >= AUTHOR_LIMIT then return "author total limit" end
end

-- A verified flag comes from the caller's sender identity check.
function Store:Accept(data, verified)
	local now = serverTime()
	if not self.byID or not now then return nil, "store unavailable" end
	local sign, wire = normalize(data)
	if not sign then return nil, wire end
	if sign.ts > now then return nil, "future timestamp" end
	self:PruneExpired(now)

	local existing = self.byID[sign.id]
	if existing then
		if Codec.Encode("S", existing) ~= wire then return nil, "ID conflict" end
		if verified == true then existing.v = true end
		return existing, "duplicate"
	end
	if now >= expiresAt(sign) then return nil, "expired" end
	local reason = self:AuthorLimit(sign)
	if reason then return nil, reason end
	sign.v = verified == true
	return self:Retain(sign)
end

local BASE36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local ID_SPACE = 36 ^ 8

local function hashID(author, now, counter)
	local input = ("%s;%.0f;%.0f"):format(author, now, counter)
	local hash = 5381
	for index = 1, #input do
		-- Every intermediate integer fits exactly in Lua 5.1's double.
		hash = (hash * 33 + input:byte(index)) % ID_SPACE
	end
	local digits = {}
	for index = 8, 1, -1 do
		local digit = hash % 36 + 1
		digits[index] = BASE36:sub(digit, digit)
		hash = math.floor(hash / 36)
	end
	return table.concat(digits)
end

function Store:Place(data)
	local now = serverTime()
	if not self.byID or not now then return nil, "store unavailable" end
	if not ns.Vocab.IsValid(data) then return nil, "invalid vocabulary" end
	local lastPlaced = self.char.lastPlaced
	if type(lastPlaced) == "number" and lastPlaced > 0 and now - lastPlaced < PLACE_INTERVAL then
		return nil, "placement interval"
	end

	local sign, reason = normalize({
		id = "00000000", a = data.a, m = data.m, x = data.x, y = data.y,
		c = data.c, t1 = data.t1, w1 = data.w1, j = data.j or 0, t2 = data.t2 or 0, w2 = data.w2 or 0, ts = now,
	})
	if not sign then return nil, reason end

	self:PruneExpired(now)
	repeat
		self.counter = self.counter + 1
		sign.id = hashID(sign.a, now, self.counter)
	until not self.byID[sign.id]

	sign.v = true
	local mine = self.char.mine
	local retiring = #mine >= OWN_LIMIT and self.byID[mine[1]] or nil
	local kept, failure = self:Retain(sign, retiring)
	if not kept then return nil, failure end
	mine[#mine + 1] = sign.id
	self.char.lastPlaced = now
	return sign
end
