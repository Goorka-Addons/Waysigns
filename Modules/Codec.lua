local ADDON_NAME, ns = ... -- luacheck: ignore 211/ADDON_NAME

local Codec = { MAP_LIMIT = 300 }
ns.Codec = Codec

local VERSION = "1"
local RECORD_BYTES = 255
local SIGN_ID_BYTES = 8
local MAX_INTEGER = 9007199254740991
local MAX_UINT32 = 4294967295
-- Type, version, 16-digit map ID, and a full comma-separated bucket.
local LIST_BYTES = #"L;1;9007199254740991;" + Codec.MAP_LIMIT * (SIGN_ID_BYTES + 1) - 1

local function decimal(min, max)
	return function(value, decoding)
		if decoding then
			if not value:match("^[0-9]+$") then return nil end
			value = tonumber(value)
		end
		if type(value) ~= "number" or not (value >= min and value <= max and value == math.floor(value)) then
			return nil
		end
		if decoding then return value end
		return ("%.0f"):format(value)
	end
end

local function signID(value)
	if type(value) == "string" and #value == SIGN_ID_BYTES and value:match("^[0-9a-z]+$") then
		return value
	end
end

local function token(value)
	if type(value) == "string" and #value > 0 and #value <= RECORD_BYTES and not value:find("[;%z\1-\31\127]") then
		return value
	end
end

local function vote(value, decoding)
	if decoding then
		if value == "+" then return 1 end
		if value == "-" then return -1 end
	else
		if value == 1 then return "+" end
		if value == -1 then return "-" end
	end
end

local function split(value, separator)
	local parts = {}
	for part in (value .. separator):gmatch("(.-)" .. separator) do
		parts[#parts + 1] = part
	end
	return parts
end

local function idList(min, max)
	return function(value, decoding)
		if decoding then value = value == "" and {} or split(value, ",") end
		if type(value) ~= "table" or #value < min or #value > max then return nil end
		local count, seen = 0, {}
		for index, id in pairs(value) do
			if type(index) ~= "number" or not (index >= 1 and index <= #value and index == math.floor(index))
				or not signID(id) or seen[id] then
				return nil
			end
			count = count + 1
			seen[id] = true
		end
		if count ~= #value then return nil end
		if decoding then return value end
		return table.concat(value, ",")
	end
end

local positive = decimal(1, MAX_INTEGER)
local coordinate = decimal(0, 1000)
local vocabID = decimal(0, MAX_INTEGER)
local fields = {
	S = {
		{ "id", signID }, { "a", token }, { "m", positive }, { "x", coordinate }, { "y", coordinate },
		{ "c", vocabID }, { "t1", vocabID }, { "w1", vocabID }, { "j", vocabID }, { "t2", vocabID },
		{ "w2", vocabID }, { "ts", positive },
	},
	V = { { "id", signID }, { "vote", vote }, { "voterHash", token } },
	D = { { "id", signID }, { "ts", positive } },
	Z = { { "m", positive }, { "count", decimal(0, Codec.MAP_LIMIT) }, { "hash", decimal(0, MAX_UINT32) } },
	L = { { "m", positive }, { "ids", idList(0, Codec.MAP_LIMIT) } },
	G = { { "ids", idList(1, 20) } },
}

-- Encode takes a record kind and a table using the names above.
-- Decode returns a fresh table with its kind. Invalid input returns nil and a reason.
function Codec.Encode(kind, record)
	local schema = fields[kind]
	if not schema or type(record) ~= "table" then return nil, "invalid record" end
	if kind == "S" and not ns.Vocab.IsValid(record) then return nil, "invalid vocabulary" end

	local parts = { kind, VERSION }
	for _, field in ipairs(schema) do
		local key, convert = field[1], field[2]
		local value = convert(record[key])
		if value == nil then return nil, "invalid " .. key end
		parts[#parts + 1] = value
	end
	local wire = table.concat(parts, ";")
	if #wire > (kind == "L" and LIST_BYTES or RECORD_BYTES) then return nil, "record too large" end
	return wire
end

function Codec.Decode(wire)
	if type(wire) ~= "string" then return nil, "invalid record" end
	local kind = wire:sub(1, 1)
	local schema = fields[kind]
	if not schema then return nil, "invalid kind" end
	if #wire > (kind == "L" and LIST_BYTES or RECORD_BYTES) then return nil, "record too large" end

	local parts = split(wire, ";")
	if #parts ~= #schema + 2 then return nil, "invalid field count" end
	if parts[1] ~= kind or parts[2] ~= VERSION then return nil, "invalid header" end

	local record = { kind = kind }
	for index, field in ipairs(schema) do
		local key, convert = field[1], field[2]
		local value = convert(parts[index + 2], true)
		if value == nil then return nil, "invalid " .. key end
		record[key] = value
	end
	if kind == "S" and not ns.Vocab.IsValid(record) then return nil, "invalid vocabulary" end
	return record
end
