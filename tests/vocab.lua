local ADDON_NAME, ns = ...

local counts = { template = 20, word = 150, join = 5, category = 6 }

ns.test("Both locale files cover all published vocabulary IDs", function()
	for _, locale in ipairs({ "enUS", "plPL" }) do
		local client = ns.newWorld():connect("Aster-Forever", { locale = locale })
		local isolated = ADDON_NAME .. "VocabularyTest"
		setfenv(assert(loadfile("Locales/" .. locale .. ".lua")), client.env)(isolated, {})
		local translations = client.env.LibStub("AceLocale-3.0"):GetLocale(isolated)
		for kind, count in pairs(counts) do
			for id = 1, count do
				local key = kind .. "." .. id
				local label = rawget(translations, key)
				assert(type(label) == "string" and #label > 0, "Missing " .. locale .. " entry " .. key)
				if kind == "template" then
					local _, placeholders = label:gsub("{X}", "")
					ns.equal(placeholders, 1, key .. " placeholders")
				end
			end
			ns.equal(client.addon.Vocab.GetLabel(kind, count + 1), nil, "Out-of-range " .. kind)
		end
	end
end)

ns.test("Vocabulary preserves the English example IDs", function()
	local vocab = ns.newWorld():connect("Aster-Forever").addon.Vocab
	local templates = {
		"Warning: {X}", "{X} ahead", "Try: {X}", "Here is {X}", "{X} needed", "Don't go without: {X}",
		"Is this {X}?", "Look for {X} nearby", "Shortcut: {X}", "Praise {X}!", "{X} respawns soon",
		"Quest: turn in at {X}",
	}
	for id, label in ipairs(templates) do
		ns.equal(vocab.GetLabel("template", id), label, "Template " .. id)
	end
	for id, label in ipairs({ "so", "but", "and then", "or", "therefore" }) do
		ns.equal(vocab.GetLabel("join", id), label, "Conjunction " .. id)
	end
	for id, label in ipairs({ "Danger", "Secret/Treasure", "Route", "Quest", "Praise", "Humor" }) do
		ns.equal(vocab.GetLabel("category", id), label, "Category " .. id)
	end
end)

ns.test("Vocabulary renders one and two parts with locale fallback", function()
	local sign = { c = 1, t1 = 1, w1 = 1 }
	local expected = {
		{ "enUS", "Warning: elite patrol", "Warning: elite patrol but hidden treasure ahead" },
		{ "plPL", "Uwaga: elitarny patrol", "Uwaga: elitarny patrol ale Przed tobą: ukryty skarb" },
		{ "deDE", "Warning: elite patrol", "Warning: elite patrol but hidden treasure ahead" },
	}
	for _, sample in ipairs(expected) do
		local client = ns.newWorld():connect("Aster-Forever", { locale = sample[1] })
		local vocab = client.addon.Vocab
		sign.j, sign.t2, sign.w2 = nil, nil, nil
		ns.equal(vocab.Render(sign), sample[2], "Single part in " .. sample[1])
		sign.j, sign.t2, sign.w2 = 0, 0, 0
		ns.equal(vocab.Render(sign), sample[2], "Wire single part in " .. sample[1])
		sign.j, sign.t2, sign.w2 = 2, 2, 14
		ns.equal(vocab.Render(sign), sample[3], "Two parts in " .. sample[1])
	end
end)

ns.test("Vocabulary substitutes word text literally", function()
	local client = ns.newWorld():connect("Aster-Forever")
	client.env.LibStub("AceLocale-3.0"):GetLocale(ADDON_NAME)["word.1"] = "100% {X}"
	ns.equal(client.addon.Vocab.Render({ c = 1, t1 = 1, w1 = 1 }), "Warning: 100% {X}", "Literal word")
end)

ns.test("Vocabulary rejects unknown IDs and incomplete parts", function()
	local vocab = ns.newWorld():connect("Aster-Forever").addon.Vocab
	local cases = {
		{ c = 7 }, { t1 = 0 }, { t1 = 1.5 }, { w1 = 151 }, { w1 = "1" },
		{ j = 0, t2 = 1, w2 = 1 }, { j = 1, t2 = 0, w2 = 1 }, { j = 1, t2 = 1 },
		{ j = 6, t2 = 1, w2 = 1 }, { j = 1, t2 = 21, w2 = 1 }, { j = 1, t2 = 1, w2 = 151 },
	}
	for index, overrides in ipairs(cases) do
		local sign = { c = 1, t1 = 1, w1 = 1 }
		for field, value in pairs(overrides) do sign[field] = value end
		ns.equal(vocab.IsValid(sign), false, "Invalid vocabulary case " .. index)
		ns.equal(vocab.Render(sign), nil, "Invalid rendering case " .. index)
	end
	ns.equal(vocab.Render(nil), nil, "Missing sign")
end)
