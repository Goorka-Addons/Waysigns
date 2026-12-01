local ADDON_NAME, ns = ...

local dev = {}
ns.dev = dev

function dev.db()
	local global = ns.db.global
	if type(global.dev) ~= "table" then
		global.dev = {}
	end
	return global.dev
end

function dev.push(listName, entry, cap)
	assert(type(cap) == "number" and cap >= 1 and cap == math.floor(cap), ADDON_NAME .. ": Invalid dev list cap")
	local db = dev.db()
	if type(db[listName]) ~= "table" then
		db[listName] = {}
	end
	local list = db[listName]
	list[#list + 1] = entry
	while #list > cap do
		table.remove(list, 1)
	end
end

function dev.resolve(path)
	local value = _G
	for part in path:gmatch("[^.]+") do
		if type(value) ~= "table" then
			return nil
		end
		value = rawget(value, part)
	end
	return value
end

local function pack(...)
	return { n = select("#", ...), ... }
end

function dev.safe(fn, ...)
	local result = pack(pcall(fn, ...))
	if not result[1] then
		-- Bounded independently of probe history; errors may contain client details.
		dev.push("errors", tostring(result[2]):sub(1, 512), 50)
	end
	return unpack(result, 1, result.n)
end
