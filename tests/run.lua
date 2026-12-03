local ADDON_NAME, ns = ...
assert(ADDON_NAME == nil and ns == nil, "Run lua tests/run.lua with no arguments")
ADDON_NAME, ns = "Waysigns", {}

local total, failed = 0, 0
ns.libs = os.getenv("WAYSIGNS_TEST_LIBS") or "Libs"

function ns.equal(actual, expected, description)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(description, tostring(expected), tostring(actual)), 2)
	end
end

function ns.test(name, fn)
	total = total + 1
	local ok, failure = xpcall(fn, debug.traceback)
	if ok then
		io.stdout:write("PASS ", name, "\n")
	else
		failed = failed + 1
		io.stderr:write("FAIL ", name, "\n", failure, "\n")
	end
end

local suites = { "tests/support/wow.lua", "tests/core.lua", "tests/vocab.lua", "tests/codec.lua", "tests/store.lua" }
for _, path in ipairs(suites) do
	assert(loadfile(path))(ADDON_NAME, ns)
end

print(("%d/%d tests passed"):format(total - failed, total))
if failed > 0 then os.exit(1) end
