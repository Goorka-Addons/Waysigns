local ADDON_NAME, ns = ...

local NOW, DAY = 1764590000, 86400
local PLAYER = "Aster-Forever"
local PLAYER_KEY = "Aster - Forever"

local function sample(index, author, map, timestamp)
	return {
		id = ("%08d"):format(index), a = author or "Traveler " .. index, m = map or 1437,
		x = 512, y = 388, c = 1, t1 = 2, w1 = 14, j = 0, t2 = 0, w2 = 0, ts = timestamp or NOW,
	}
end

local function bucketSize(bucket)
	local size = 0
	for _ in pairs(bucket or {}) do size = size + 1 end
	return size
end

local function verifyBuckets(client, expected)
	local total = 0
	for map, bucket in pairs(client.addon.db.global.signs) do
		assert(bucketSize(bucket) > 0 and bucketSize(bucket) <= 300, "Map bucket size")
		for id, sign in pairs(bucket) do
			ns.equal(sign.id, id, "Persisted ID")
			ns.equal(sign.m, map, "Persisted map")
			ns.equal(client.addon.Store:Get(id, map), sign, "Index matches persisted record")
			total = total + 1
		end
	end
	ns.equal(total, expected, "Persisted total")
	ns.equal(client.addon.Store.count, total, "Index count")
end

ns.test(ADDON_NAME .. " accepts, deduplicates and removes validated signs", function()
	local client = ns.newWorld():connect(PLAYER)
	local store = client.addon.Store
	local data = sample(1, "Żagiel Srebrny")
	data.v, data.up = true, { "fake" }
	local sign = assert(store:Accept(data))
	ns.equal(sign.a, data.a, "Preserved author")
	ns.equal(sign.v, false, "Caller controls verification")
	ns.equal(next(sign.up), nil, "Vote data is independent of sign messages")
	data.x = 0
	ns.equal(sign.x, 512, "Store owns its copy")
	ns.equal(store:Get(sign.id, sign.m), sign, "Lookup by ID and map")
	ns.equal(store:Get(sign.id, sign.m + 1), nil, "Wrong-map lookup")

	local conflicting, reason = store:Accept(data, true)
	ns.equal(conflicting, nil, "Conflicting sign rejected")
	ns.equal(reason, "ID conflict", "Conflict status")
	ns.equal(sign.v, false, "Conflicting message cannot verify a sign")
	data.x = sign.x
	local duplicate, status = store:Accept(data, true)
	ns.equal(duplicate, sign, "Duplicate returns stored sign")
	ns.equal(status, "duplicate", "Duplicate status")
	ns.equal(sign.v, true, "Identical verified record upgrades authorship")
	assert(store:Accept(data))
	ns.equal(sign.v, true, "Forwarded duplicate cannot downgrade verification")
	ns.equal(store:Accept(sample(2, "Author;extra")), nil, "Invalid wire fields")
	verifyBuckets(client, 1)

	ns.equal(store:Remove(sign.id, sign.m + 1), false, "Wrong-map removal")
	ns.equal(store:Remove(sign.id, sign.m), true, "Known removal")
	ns.equal(store:Remove(sign.id), false, "Duplicate removal")
	ns.equal(store:Get(sign.id), nil, "Index after removal")
	verifyBuckets(client, 0)
end)

ns.test("Store uses a 30-second author interval across maps and accepts out-of-order history", function()
	local store = ns.newWorld():connect(PLAYER).addon.Store
	assert(store:Accept(sample(1, "Traveler", 1, NOW - 60)))
	assert(store:Accept(sample(2, "Traveler", 2, NOW - 90)))
	assert(store:Accept(sample(3, "Traveler", 3, NOW - 30)))
	local received, reason = store:Accept(sample(4, "Traveler", 4, NOW - 31))
	ns.equal(received, nil, "29-second gap")
	ns.equal(reason, "author interval", "Spacing rejection status")
	assert(store:Accept(sample(5, "Traveler", 4, NOW)))
	assert(store:Accept(sample(6, "Different traveler", 4, NOW - 31)))
end)

ns.test("Store enforces both receiver-side author caps and frees room after removal", function()
	local client = ns.newWorld():connect(PLAYER)
	local store = client.addon.Store
	local start = NOW - 1000
	for index = 1, 5 do
		assert(store:Accept(sample(index, "Traveler", 1, start + index * 30)))
	end
	local rejected, reason = store:Accept(sample(31, "Traveler", 1, start + 31 * 30))
	ns.equal(rejected, nil, "Sixth sign on one map")
	ns.equal(reason, "author map limit", "Map cap status")
	for index = 6, 30 do
		local map = math.floor((index - 1) / 5) + 1
		assert(store:Accept(sample(index, "Traveler", map, start + index * 30)))
	end
	local nextSign = sample(31, "Traveler", 7, start + 31 * 30)
	rejected, reason = store:Accept(nextSign)
	ns.equal(rejected, nil, "31st sign by one author")
	ns.equal(reason, "author total limit", "Author cap status")
	verifyBuckets(client, 30)
	assert(store:Remove("00000001", 1))
	assert(store:Accept(nextSign))
	verifyBuckets(client, 30)
end)

ns.test("Store enforces local placement spacing and retains the newest 20 signs", function()
	local world = ns.newWorld()
	local client = world:connect(PLAYER)
	local data = sample(1, "Traveler")
	data.j, data.t2, data.w2 = nil, nil, nil
	local first = assert(client.addon.Store:Place(data))
	assert(first.id:match("^[0-9a-z]+$") and #first.id == 8, "Eight base36 characters")
	ns.equal(first.ts, NOW, "Placement uses server time")
	ns.equal(first.v, true, "Local authorship is verified")
	ns.equal(first.j, 0, "One-part sign uses zero sentinel")
	world.time = 29
	local saved = client:disconnect()
	client = world:connect(PLAYER, { saved = saved })
	local store = client.addon.Store
	local rejected, reason = store:Place(data)
	ns.equal(rejected, nil, "29 seconds after reload")
	ns.equal(reason, "placement interval", "Local spacing status")
	local last
	for index = 1, 20 do
		world.time = index * 30
		last = assert(store:Place(data))
	end
	verifyBuckets(client, 20)
	ns.equal(store:Get(first.id), nil, "Oldest own sign retired")
	local char = client.addon.db.char
	ns.equal(#char.mine, 20, "Character cap")
	ns.equal(char.mine[20], last.id, "Newest own sign listed")
	ns.equal(char.lastPlaced, NOW + 600, "Last successful placement")
	local reloaded = world:connect(PLAYER, { saved = client:disconnect() })
	verifyBuckets(reloaded, 20)
	ns.equal(#reloaded.addon.db.char.mine, 20, "Local placements survive reload on the same map")
end)

ns.test("Store retries local ID collisions and removes offline character references", function()
	local world = ns.newWorld()
	local data = sample(1, "Traveler")
	local firstClient = world:connect(PLAYER)
	local first = assert(firstClient.addon.Store:Place(data))
	local secondClient = world:connect("Bran-Forever", { saved = firstClient:disconnect() })
	local store = secondClient.addon.Store
	-- A fresh placement counter, same author and same server second produce the first ID again.
	local second = assert(store:Place(data))
	assert(first.id ~= second.id, "Placement retries the collision")
	verifyBuckets(secondClient, 2)
	assert(store:Remove(first.id))
	ns.equal(#secondClient.addon.db.sv.char[PLAYER_KEY].mine, 0, "Offline owner reference removed")
	ns.equal(secondClient.addon.db.char.mine[1], second.id, "Active owner reference retained")
	verifyBuckets(secondClient, 1)
end)

ns.test("Store expires signs on the server-time boundary and rebuilds saved indexes", function()
	local old = sample(1, "Older", 1, NOW - 14 * DAY)
	local thenCurrent = sample(2, "Current", 1, old.ts + 1)
	local saved = {
		global = { version = 1, signs = { [1] = {
			[old.id] = old, [thenCurrent.id] = thenCurrent, ["bad key"] = sample(3),
		} } },
		char = { [PLAYER_KEY] = { mine = { old.id, thenCurrent.id, "00000099", thenCurrent.id } } },
	}
	local world = ns.newWorld()
	local client = world:connect(PLAYER, { saved = saved })
	local store = client.addon.Store
	ns.equal(store:Get(old.id), nil, "Expired sign purged on initialization")
	assert(store:Get(thenCurrent.id))
	ns.equal(#client.addon.db.char.mine, 1, "Stale and duplicate own references removed")
	verifyBuckets(client, 1)
	local expired, reason = store:Accept(old)
	ns.equal(expired, nil, "Expired replay")
	ns.equal(reason, "expired", "Expiry status")
	local future = sample(4, "Future", 1, NOW + 1)
	local tooEarly, futureReason = store:Accept(future)
	ns.equal(tooEarly, nil, "Future record")
	ns.equal(futureReason, "future timestamp", "Future timestamp status")
	world.time = 1
	ns.equal(store:Get(thenCurrent.id), nil, "Expires at the boundary during play")
	ns.equal(#client.addon.db.char.mine, 0, "Expiry removes the own reference")
	assert(store:Accept(future))
	verifyBuckets(client, 1)
end)

ns.test("Store respects persisted vote bonuses and the 60-day lifetime cap", function()
	local extended = sample(1, "Supported", 1, NOW - 15 * DAY)
	extended.up, extended.dn = { a = 1, b = 1, c = 1 }, { d = 1 }
	local capped = sample(2, "Popular", 1, NOW - 60 * DAY + 1)
	capped.up = {}
	for index = 1, 64 do capped.up["p" .. index] = 1 end
	local saved = { global = { version = 1, signs = { [1] = {
		[extended.id] = extended, [capped.id] = capped,
	} } } }
	local world = ns.newWorld()
	local store = world:connect(PLAYER, { saved = saved }).addon.Store
	local sign, status = store:Accept(extended)
	assert(sign)
	ns.equal(status, "duplicate", "Live duplicate after 14 days")
	ns.equal(sign.up.a, 1, "Saved votes retained")
	assert(store:Get(capped.id), "Capped sign at 60 days minus one second")
	world.time = 1
	ns.equal(store:Get(capped.id), nil, "Expires at the 60-day cap")
	world.time = DAY
	ns.equal(store:Get(extended.id), nil, "Expires after its net vote bonus")
end)

ns.test("Store applies map eviction by score, then age and ID", function()
	local bucket = {}
	for index = 1, 300 do
		local sign = sample(index)
		bucket[sign.id] = sign
	end
	bucket["00000002"].dn = { a = 1 }
	bucket["00000003"].ts = NOW - 2
	bucket["00000004"].ts = NOW - 2
	bucket["00000004"].up = { a = 1 }
	local saved = { global = { version = 1, signs = { [1437] = bucket } } }
	local client = ns.newWorld():connect(PLAYER, { saved = saved })
	local store = client.addon.Store

	assert(store:Accept(sample(301)))
	ns.equal(store:Get("00000002"), nil, "Negative score evicted first")
	assert(store:Accept(sample(302)))
	ns.equal(store:Get("00000003"), nil, "Oldest equal-score record evicted next")
	assert(store:Accept(sample(303)))
	ns.equal(store:Get("00000001"), nil, "Lower ID breaks an age and score tie")
	assert(store:Get("00000004"), "Older positive-score record survives")
	verifyBuckets(client, 300)
end)

ns.test("Store preserves the global 5000-sign cap and reloads the same buckets", function()
	local world = ns.newWorld()
	local client = world:connect(PLAYER)
	local store = client.addon.Store
	for index = 1, 5000 do
		local map = math.floor((index - 1) / 250) + 1
		assert(store:Accept(sample(index, nil, map, index == 2 and NOW - 30 or NOW)))
	end
	local rejected, reason = store:Accept(sample(5001, nil, 21, NOW - 31))
	ns.equal(rejected, nil, "Candidate below the eviction cutoff")
	ns.equal(reason, "evicted", "Capacity rejection status")
	assert(store:Get("00000002", 1), "Rejected insertion preserves existing sign")
	local incoming = assert(store:Accept(sample(5001, nil, 21)))
	ns.equal(store:Get("00000002"), nil, "Oldest sign evicted across buckets")
	verifyBuckets(client, 5000)
	client = world:connect(PLAYER, { saved = client:disconnect() })
	ns.equal(client.addon.Store:Get("00000002"), nil, "Eviction survives reload")
	ns.equal(client.addon.Store:Get(incoming.id, 21).a, incoming.a, "Replacement survives reload")
	verifyBuckets(client, 5000)
end)

ns.test("Store leaves an incompatible save and a save without server time untouched", function()
	local future = { global = { version = 2, signs = { keep = true } } }
	local unsupported = ns.newWorld():connect(PLAYER, { saved = future })
	ns.equal(unsupported.addon.Store:Accept(sample(1)), nil, "Future schema storage unavailable")
	ns.equal(future.global.signs.keep, true, "Future sign data preserved")
	local saved = { global = { version = 1, signs = { keep = true } } }
	local offline = ns.newWorld():connect(PLAYER, { saved = saved, noServerTime = true })
	ns.equal(offline.addon.Store:Place(sample(1)), nil, "Placement requires the server clock")
	ns.equal(offline.addon.Store:Accept(sample(1)), nil, "Reception requires the server clock")
	ns.equal(saved.global.signs.keep, true, "No purge without the server clock")
end)

ns.test("Store restores persisted signs when the clock first becomes ready at login", function()
	local sign = sample(1, nil, 1)
	local saved = { global = { version = 1, signs = { [1] = { [sign.id] = sign } } } }
	local client = ns.newWorld():connect(PLAYER, { saved = saved, clockAfterLogin = true })
	verifyBuckets(client, 1)
	ns.equal(client.addon.Store:Get(sign.id, 1).ts, NOW, "Lookup restored during enable")
end)

ns.test("Store resolves duplicate persisted IDs by deterministic rank", function()
	local sign = sample(1, nil, 1)
	local duplicate = sample(1, nil, 2)
	local saved = { global = { version = 1, signs = {
		[2] = { [duplicate.id] = duplicate }, [1] = { [sign.id] = sign },
	} } }
	local client = ns.newWorld():connect(PLAYER, { saved = saved })
	verifyBuckets(client, 1)
	assert(client.addon.Store:Get(sign.id, 1))
	ns.equal(client.addon.Store:Get(sign.id, 2), nil, "Duplicate bucket removed")
end)
