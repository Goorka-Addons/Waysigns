local ADDON_NAME, ns = ...

local L = LibStub("AceLocale-3.0"):GetLocale(ADDON_NAME)
local Vocab = {}
ns.Vocab = Vocab

local counts = { template = 20, word = 150, join = 5, category = 6 }

local function validID(id, max)
	return type(id) == "number" and id >= 1 and id <= max and id == math.floor(id)
end

function Vocab.GetLabel(kind, id)
	local count = counts[kind]
	if count and validID(id, count) then
		return L[kind .. "." .. id]
	end
end

function Vocab.IsValid(sign)
	if type(sign) ~= "table" or not validID(sign.c, counts.category)
		or not validID(sign.t1, counts.template) or not validID(sign.w1, counts.word) then
		return false
	end

	local j, t2, w2 = sign.j, sign.t2, sign.w2
	if (j == nil and t2 == nil and w2 == nil) or (j == 0 and t2 == 0 and w2 == 0) then
		return true
	end
	return validID(j, counts.join) and validID(t2, counts.template) and validID(w2, counts.word)
end

local function renderPart(template, word)
	local label = Vocab.GetLabel("word", word)
	local rendered = Vocab.GetLabel("template", template):gsub("{X}", function() return label end)
	return rendered
end

function Vocab.Render(sign)
	if not Vocab.IsValid(sign) then return nil end
	local first = renderPart(sign.t1, sign.w1)
	if not sign.j or sign.j == 0 then return first end
	return first .. " " .. Vocab.GetLabel("join", sign.j) .. " " .. renderPart(sign.t2, sign.w2)
end
