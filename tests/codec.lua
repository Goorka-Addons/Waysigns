local ADDON_NAME, ns = ...

local function codec()
	local client = ns.newWorld():connect("Aster-Forever")
	return assert(client.addon.Codec, ADDON_NAME .. " codec is loaded")
end

local function testIDs(count)
	local ids = {}
	for index = 1, count do ids[index] = ("%08d"):format(index) end
	return ids
end

local function rejected(result, reason)
	ns.equal(result, nil, "Invalid record")
	assert(type(reason) == "string" and #reason > 0, "Invalid record needs a reason")
end

ns.test("Codec round-trips all six version-1 records", function()
	local reader = codec()
	local samples = {
		"S;1;k3f9a0qz;Żagiel Srebrny, II;1437;0;1000;1;2;14;0;0;0;1764590000",
		"S;1;k3f9a0qz;  Żagiel  ;1437;512;388;6;20;150;5;1;1;1764590000",
		"V;1;k3f9a0qz;+;h7Gk2", "V;1;k3f9a0qz;-;H7gK2",
		"D;1;k3f9a0qz;1764590000",
		"Z;1;1437;300;4294967295", "Z;1;1437;0;0",
		"L;1;1437;k3f9a0qz,00000001", "L;1;1437;",
		"G;1;k3f9a0qz,00000001",
	}
	for _, sample in ipairs(samples) do
		local record = assert(reader.Decode(sample))
		ns.equal(record.kind, sample:sub(1, 1), "Record kind")
		ns.equal(reader.Encode(record.kind, record), sample, "Round trip")
	end
	local sign = assert(reader.Decode(samples[1]))
	ns.equal(sign.a, "Żagiel Srebrny, II", "Opaque author bytes")
	ns.equal(sign.x, 0, "Minimum coordinate")
	ns.equal(sign.y, 1000, "Maximum coordinate")
	ns.equal(assert(reader.Decode(samples[3])).vote, 1, "Helpful vote")
	ns.equal(assert(reader.Decode(samples[4])).vote, -1, "Unhelpful vote")
end)

ns.test("Codec rejects malformed wire fields and unexpected headers", function()
	local reader = codec()
	local cases = {
		"", "Q;1;k3f9a0qz", "DD;1;k3f9a0qz;1", "D;2;k3f9a0qz;1", "D;01;k3f9a0qz;1",
		"D;1;k3f9a0qz", "D;1;k3f9a0qz;1;", "D;1;k3f9a0q;1", "D;1;k3f9a0qzz;1",
		"D;1;k3f9a0Qz;1", "D;1;k3f9_0qz;1", "D;1;k3f9a0qz;0", "D;1;k3f9a0qz;-1",
		"D;1;k3f9a0qz;1.0", "D;1;k3f9a0qz;1e3", "D;1;k3f9a0qz; 1", "D;1;k3f9a0qz;9007199254740992",
		"S;1;k3f9a0qz;;1;0;0;1;1;1;0;0;0;1", "S;1;k3f9a0qz;A;B;1;0;0;1;1;1;0;0;0;1",
		"S;1;k3f9a0qz;A;0;0;0;1;1;1;0;0;0;1", "S;1;k3f9a0qz;A;1;1001;0;1;1;1;0;0;0;1",
		"S;1;k3f9a0qz;A;1;0;-1;1;1;1;0;0;0;1", "S;1;k3f9a0qz;A;1;0;0;7;1;1;0;0;0;1",
		"S;1;k3f9a0qz;A;1;0;0;1;21;1;0;0;0;1", "S;1;k3f9a0qz;A;1;0;0;1;1;151;0;0;0;1",
		"S;1;k3f9a0qz;A;1;0;0;1;1;1;0;1;0;1", "S;1;k3f9a0qz;A;1;0;0;1;1;1;1;0;0;1",
		"V;1;k3f9a0qz;1;hash", "V;1;k3f9a0qz;+;", "V;1;k3f9a0qz;+;hash\n",
		"Z;1;1437;301;0", "Z;1;1437;0;4294967296",
		"L;1;1;k3f9a0qz,", "L;1;1;,k3f9a0qz", "L;1;1;k3f9a0qz,,00000001",
		"G;1;", "G;1;k3f9a0qz,k3f9a0qz",
	}
	for _, sample in ipairs(cases) do rejected(reader.Decode(sample)) end
	for byte = 0, 31 do
		rejected(reader.Decode("S;1;k3f9a0qz;A" .. string.char(byte) .. ";1;0;0;1;1;1;0;0;0;1"))
	end
	rejected(reader.Decode("V;1;k3f9a0qz;+;hash" .. string.char(127)))
	rejected(reader.Decode({}))
end)

ns.test("Codec rejects incomplete or invalid records on encode", function()
	local reader = codec()
	local sign = { id = "k3f9a0qz", a = "A", m = 1, x = 0, y = 0, c = 1, t1 = 1, w1 = 1, ts = 1 }
	rejected(reader.Encode("S", sign))
	sign.j, sign.t2, sign.w2 = 0, 0, 0
	for field, invalid in pairs({ a = "A;B", m = math.huge, x = 0 / 0, y = 0.5, ts = "1" }) do
		local saved = sign[field]
		sign[field] = invalid
		rejected(reader.Encode("S", sign))
		sign[field] = saved
	end
	rejected(reader.Encode("V", { id = sign.id, vote = 0, voterHash = "hash" }))
	rejected(reader.Encode("G", { ids = { [1] = sign.id, [3] = "00000001" } }))
	rejected(reader.Encode("G", { ids = { sign.id, sign.id } }))
	rejected(reader.Encode("G", { ids = { sign.id, note = "extra key" } }))
	rejected(reader.Encode("X", {}))
	rejected(reader.Encode("S", nil))
end)

ns.test("Codec enforces record byte and reconciliation list boundaries", function()
	local reader = codec()
	local prefix = "V;1;k3f9a0qz;+;"
	local hash = ("ą"):rep(math.floor((255 - #prefix) / 2)) .. ("x"):rep((255 - #prefix) % 2)
	local atLimit = assert(reader.Encode("V", { id = "k3f9a0qz", vote = 1, voterHash = hash }))
	ns.equal(#atLimit, 255, "Record byte limit")
	ns.equal(assert(reader.Decode(atLimit)).voterHash, hash, "Exact payload at byte limit")
	rejected(reader.Decode(atLimit .. "x"))
	rejected(reader.Encode("V", { id = "k3f9a0qz", vote = 1, voterHash = hash .. "x" }))

	local map = 9007199254740991
	local list = assert(reader.Encode("L", { m = map, ids = testIDs(300) }))
	assert(#list > 255, "L uses chunking above the record limit")
	local decoded = assert(reader.Decode(list))
	ns.equal(decoded.m, map, "Largest exact map ID")
	ns.equal(#decoded.ids, 300, "Full map bucket")
	ns.equal(decoded.ids[300], "00000300", "Last list ID")
	rejected(reader.Decode("L;1;1;" .. table.concat(testIDs(301), ",")))
	rejected(reader.Decode(list .. ",00000301"))
	rejected(reader.Encode("L", { m = 1, ids = testIDs(301) }))

	local get = assert(reader.Encode("G", { ids = testIDs(20) }))
	ns.equal(#assert(reader.Decode(get)).ids, 20, "Full reconciliation request")
	rejected(reader.Decode("G;1;" .. table.concat(testIDs(21), ",")))
	rejected(reader.Encode("G", { ids = testIDs(21) }))
end)
